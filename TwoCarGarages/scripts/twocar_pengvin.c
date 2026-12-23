#include "pengvin_mod.h"
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static const pengvin_host_api_t *g_host = NULL;

static pengvin_utf8_t make_utf8(const char *s) {
    pengvin_utf8_t u;
    struct {
        const char *p;
        size_t n;
    } tmp = {s, strlen(s)};
    PENGVIN_STATIC_ASSERT(sizeof(u) == sizeof(tmp), "utf8 size");
    memcpy(&u, &tmp, sizeof(u));
    return u;
}

static void log_msg(const char *msg) {
    if (g_host && g_host->log) {
        g_host->log(g_host->ctx, PENGVIN_LOG_INFO, make_utf8(msg));
    }
}

typedef struct {
    uint64_t vtable;
    uint64_t device;
    char name[256];
    int32_t name_offset;
    int32_t pad;
} relative_device_t;

PENGVIN_STATIC_ASSERT(sizeof(relative_device_t) == 0x118, "relative_device_t size");

static relative_device_t g_dev;
static uint64_t g_local_device = 0;
static uintptr_t g_fix_name = 0;
static uintptr_t g_vtable_cands[32];
static size_t g_vtable_cand_count = 0;
static volatile uint64_t g_relative_vtable = 0;
static bool g_vtable_logged = false;
static volatile int g_hits = 0;
static __thread int tl_match = 0;

static const uint8_t kSigCheck[] = {0x8A, 0x42, 0x08, 0xA8, 0x01, 0x0F, 0x94, 0xC2, 0xE9};
static const uint8_t kXorDl[] = {0x30, 0xD2, 0x90};
static const uint8_t kGetDeviceHead[] = {0x56, 0x57, 0x53, 0x48, 0x83, 0xEC, 0x30};
static const int16_t kGetDevice[] = {
    0x56, 0x57, 0x53, 0x48, 0x83, 0xEC, 0x30, 0x89, 0xD3, 0x48, 0x89, 0xCE,
    0xE8, -1,   -1,   -1,   -1,   0x8A, 0x0E, 0x48, 0x83, 0xF8, 0x0F, 0xBA,
    0x0F, 0x00, 0x00, 0x00, 0x48, 0x0F, 0x42, 0xD0, 0x80, 0xF9, 0x3A
};
static const int16_t kLocalLea[] = {
    0x48, 0x8D, 0x05, -1, -1, -1, -1, 0x48, 0x85, 0xC9, 0x0F, 0x85
};
static const int16_t kCtor[] = {
    0x56, 0x48, 0x83, 0xEC, 0x20, 0x48, 0x89, 0xCE, 0xE8, -1,   -1,   -1,   -1,   0x48,
    0x8D, 0x05, -1,   -1,   -1,   -1,   0x48, 0x89, 0x06, 0x48, 0xC7, 0x46, 0x08, 0x00,
    0x00, 0x00, 0x00, 0x48, 0x89, 0xF0, 0x48, 0x83, 0xC4, 0x20, 0x5E, 0xC3
};
static const int16_t kFixName[] = {
    0x41, 0x56, 0x56, 0x57, 0x53, 0x48, 0x83, 0xEC, 0x28, 0x48, 0x89, 0xCB, 0x4C, 0x89,
    0xC1, 0x4C, 0x89, 0xC7, 0x48, 0x89, 0xD6, 0xE8, -1,   -1,   -1,   -1,   0x4C, 0x8D,
    0x35, -1,   -1,   -1,   -1,   0x84, 0xC0, 0x74, -1,   0x48, 0x85, 0xFF
};
static const uint8_t kNameAt10[] = {0x48, 0x8D, 0x41, 0x10, 0xC3};

static bool match_masked(const uint8_t *p, const int16_t *pat, size_t n) {
    for (size_t i = 0; i < n; i++) {
        if (pat[i] >= 0 && p[i] != (uint8_t)pat[i]) return false;
    }
    return true;
}

static uintptr_t rip_target_buf(uintptr_t addr, const uint8_t *at, size_t end) {
    int32_t rel = 0;
    memcpy(&rel, at + end - 4, 4);
    return (uintptr_t)((int64_t)(addr + end) + (int64_t)rel);
}

static uint16_t rd16(const uint8_t *p) { uint16_t v; memcpy(&v, p, 2); return v; }
static uint32_t rd32(const uint8_t *p) { uint32_t v; memcpy(&v, p, 4); return v; }

static bool is_relative_vtable(uintptr_t vt_addr) {
    uint64_t slots[64];
    if (!g_host->memory.read(vt_addr, (uint8_t *)slots, sizeof(slots))) return false;
    uintptr_t debug_name = (uintptr_t)slots[62];
    uintptr_t attrs = (uintptr_t)slots[45];
    if (!debug_name || !attrs) return false;
    uint8_t dn[5];
    if (!g_host->memory.read(debug_name, dn, sizeof(dn))) return false;
    if (memcmp(dn, kNameAt10, sizeof(kNameAt10)) != 0) return false;
    uint8_t code[64];
    if (!g_host->memory.read(attrs, code, sizeof(code))) return false;
    for (size_t i = 0; i < 59; i++) {
        if (code[i] != 0xE8) continue;
        int32_t rel = 0;
        memcpy(&rel, code + i + 1, 4);
        uintptr_t target = (uintptr_t)((int64_t)(attrs + i + 5) + (int64_t)rel);
        if (target == g_fix_name) return true;
    }
    return false;
}

static bool relative_ready(void) {
    uint64_t vt = __atomic_load_n(&g_relative_vtable, __ATOMIC_ACQUIRE);
    if (vt) return true;
    if (!g_local_device || !g_fix_name) return false;
    for (size_t i = 0; i < g_vtable_cand_count; i++) {
        if (is_relative_vtable(g_vtable_cands[i])) {
            g_dev.vtable = (uint64_t)g_vtable_cands[i];
            g_dev.device = g_local_device;
            __atomic_store_n(&g_relative_vtable, (uint64_t)g_vtable_cands[i], __ATOMIC_RELEASE);
            char msg[128];
            snprintf(msg, sizeof(msg), "fiDeviceRelative vtable pronta: 0x%llx",
                     (unsigned long long)g_vtable_cands[i]);
            log_msg(msg);
            return true;
        }
    }
    if (!g_vtable_logged) {
        g_vtable_logged = true;
        log_msg("vtable de fiDeviceRelative ainda nao encontrada no boot; tentando ao abrir arquivo");
    }
    return false;
}

static bool path_eq_ci(const char *a, const char *b) {
    while (*a && *b) {
        char ca = *a == '\\' ? '/' : *a;
        char cb = *b == '\\' ? '/' : *b;
        if (ca >= 'A' && ca <= 'Z') ca += 32;
        if (cb >= 'A' && cb <= 'Z') cb += 32;
        if (ca != cb) return false;
        a++;
        b++;
    }
    return *a == '\0' && *b == '\0';
}

static bool read_cstr_safe(uintptr_t addr, char *out, size_t cap) {
    if (!addr || cap < 16) return false;
    if (!g_host->memory.is_readable(addr, 10)) return false;
    uint8_t head[10];
    if (!g_host->memory.read(addr, head, 10)) return false;
    char prefix[11];
    for (int i = 0; i < 10; i++) {
        char c = (char)head[i];
        if (c == '\\') c = '/';
        if (c >= 'A' && c <= 'Z') c += 32;
        prefix[i] = c;
    }
    prefix[10] = '\0';
    if (strcmp(prefix, "story000:/") != 0) return false;

    for (size_t i = 0; i + 1 < cap; i++) {
        uint8_t b = 0;
        if (!g_host->memory.read(addr + i, &b, 1)) return false;
        out[i] = (char)b;
        if (b == 0) return true;
    }
    out[cap - 1] = '\0';
    return true;
}

static void on_get_device_before(uintptr_t user, pengvin_regs_t *regs) {
    (void)user;
    tl_match = 0;
    if (!regs || (regs->rdx & 1u) == 0) return;
    char path[128];
    if (!read_cstr_safe((uintptr_t)regs->rcx, path, sizeof(path))) return;
    if (path_eq_ci(path, "story000:/data/itemdatabase/catalog_sp.rpf") ||
        path_eq_ci(path, "story000:/levels/americas/script_data.rpf")) {
        tl_match = 1;
        int n = __atomic_fetch_add(&g_hits, 1, __ATOMIC_RELAXED);
        if (n < 10) {
            char msg[192];
            snprintf(msg, sizeof(msg), "redirecionando arquivo: %s", path);
            log_msg(msg);
        }
    }
}

static void on_get_device_after(uintptr_t user, pengvin_regs_t *regs) {
    (void)user;
    if (!tl_match || !regs) return;
    tl_match = 0;
    if (relative_ready()) {
        regs->rax = (uint64_t)(uintptr_t)&g_dev;
    }
}

bool pengvin_mod_entry(const pengvin_host_api_t *host, pengvin_mod_callbacks_t *callbacks) {
    if (!host || !callbacks || host->abi_version != PENGVIN_MOD_ABI_VERSION ||
        host->size < sizeof(pengvin_host_api_t) ||
        callbacks->size < sizeof(pengvin_mod_callbacks_t)) {
        return false;
    }
    g_host = host;

    char host_story[512];
    if (host->mod_dir.len == 0 || host->mod_dir.len + 16 >= sizeof(host_story)) {
        log_msg("ERROR: mod_dir invalido");
        return false;
    }
    memcpy(host_story, host->mod_dir.data, host->mod_dir.len);
    host_story[host->mod_dir.len] = '\0';
    strcat(host_story, "/story000");

    uint8_t title_path[256];
    size_t tlen = host->session.to_title_path(
        host->session.ctx, make_utf8(host_story), title_path, sizeof(title_path) - 2);
    if (tlen == 0 || tlen + 2 >= sizeof(g_dev.name)) {
        log_msg("ERROR: falha ao converter caminho para Windows/title");
        return false;
    }
    memset(&g_dev, 0, sizeof(g_dev));
    memcpy(g_dev.name, title_path, tlen);
    g_dev.name[tlen] = '\\';
    g_dev.name[tlen + 1] = '\0';
    g_dev.name_offset = 10; /* strlen("story000:/") */

    char msg[320];
    snprintf(msg, sizeof(msg), "pasta loose no jogo: %s", g_dev.name);
    log_msg(msg);

    uintptr_t base = host->title_base;
    uint8_t dos[64];
    if (!base || !host->memory.read(base, dos, sizeof(dos)) || rd16(dos) != 0x5A4D) {
        log_msg("ERROR: cabecalho DOS invalido");
        return false;
    }
    uint32_t lfanew = rd32(dos + 0x3C);
    uint8_t nt[0x18];
    if (!host->memory.read(base + lfanew, nt, sizeof(nt)) || rd32(nt) != 0x00004550) {
        log_msg("ERROR: cabecalho NT invalido");
        return false;
    }
    uint16_t nsec = rd16(nt + 6);
    uint16_t opt_sz = rd16(nt + 0x14);
    uintptr_t sec_base = base + lfanew + 0x18 + opt_sz;

    uintptr_t sig_addr = 0, gd_addr = 0, fix_addr = 0;
    size_t sig_hits = 0, gd_hits = 0, fix_hits = 0;

    for (uint16_t s = 0; s < nsec; s++) {
        uint8_t sec[40];
        if (!host->memory.read(sec_base + (uintptr_t)s * 40, sec, 40)) continue;
        uint32_t chars = rd32(sec + 0x24);
        if ((chars & 0x20000000u) == 0) continue;
        uint32_t vsz = rd32(sec + 0x08);
        uint32_t rva = rd32(sec + 0x0C);
        uint32_t rsz = rd32(sec + 0x10);
        uint32_t len = vsz < rsz ? vsz : rsz;
        if (!len) continue;
        uint8_t *buf = (uint8_t *)malloc(len);
        if (!buf) continue;
        if (host->memory.read(base + rva, buf, len)) {
            for (uint32_t j = 0; j + sizeof(kSigCheck) <= len; j++) {
                if (buf[j] == kSigCheck[0] &&
                    memcmp(buf + j, kSigCheck, 5) == 0 &&
                    (memcmp(buf + j + 5, kSigCheck + 5, 4) == 0 ||
                     memcmp(buf + j + 5, kXorDl, 3) == 0)) {
                    sig_addr = base + rva + j;
                    sig_hits++;
                }
            }
            for (uint32_t j = 0; j + 35 <= len; j++) {
                if (buf[j] == 0x56 && match_masked(buf + j, kGetDevice, 35)) {
                    gd_addr = base + rva + j;
                    gd_hits++;
                    for (uint32_t i = 0; i + 12 <= 0x200 && j + i + 12 <= len && !g_local_device; i++) {
                        if (match_masked(buf + j + i, kLocalLea, 12)) {
                            g_local_device = (uint64_t)rip_target_buf(base + rva + j + i, buf + j + i, 7);
                        }
                    }
                }
            }
            for (uint32_t j = 0; j + 40 <= len; j++) {
                if (buf[j] == 0x41 && match_masked(buf + j, kFixName, 40)) {
                    fix_addr = base + rva + j;
                    fix_hits++;
                }
                if (buf[j] == 0x56 && match_masked(buf + j, kCtor, 40)) {
                    if (g_vtable_cand_count < 32) {
                        g_vtable_cands[g_vtable_cand_count++] =
                            rip_target_buf(base + rva + j + 13, buf + j + 13, 7);
                    }
                }
            }
        }
        free(buf);
    }

    if (sig_hits != 1) {
        log_msg("ERROR: padrao da trava de assinatura RPF nao encontrado");
        return false;
    }
    if (gd_hits != 1 || !g_local_device || fix_hits != 1 || g_vtable_cand_count == 0) {
        log_msg("ERROR: funcoes GetDevice/FixName nao encontradas");
        return false;
    }
    g_fix_name = fix_addr;

    uint8_t cur[3];
    if (!host->memory.read(sig_addr + 5, cur, 3)) return false;
    if (memcmp(cur, kXorDl, 3) == 0) {
        log_msg("assinatura RPF ja estava desativada");
    } else if (!host->hooks.stage_patch(
                   host->hooks.ctx, sig_addr + 5, kSigCheck + 5, kXorDl, 3)) {
        log_msg("ERROR: falha ao aplicar patch de assinatura RPF");
        return false;
    } else {
        log_msg("trava de assinatura RPF desativada");
    }

    relative_ready();

    if (!host->hooks.stage_entry(
            host->hooks.ctx, gd_addr, kGetDeviceHead, sizeof(kGetDeviceHead),
            on_get_device_before, on_get_device_after, 0, NULL)) {
        log_msg("ERROR: falha ao instalar hook em GetDevice");
        return false;
    }

    log_msg("Two-Car Garages carregado com sucesso!");
    return true;
}
