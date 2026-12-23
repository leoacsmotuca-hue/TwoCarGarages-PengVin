# Two-Car Garages (Linux / PengVIn)

Versão adaptada para **Linux (PengVIn)** do mod **Two-Car Garages** (originalmente criado por `DarthPotato` para Windows).

Este mod para o **modo história do GTA VI** transforma **11 garagens de 1 vaga** em **garagens reais de 2 carros**: todas as garagens vendidas no aplicativo *Vice City Real Estate*, exceto o pequeno depósito da missão de Halifax (que realmente não tem espaço para dois veículos).

O próprio jogo passa a gerenciar os dois carros normalmente: o portão abre para o segundo veículo, ambos ficam registrados, reaparecem nas respectivas vagas após morrer ou recarregar o jogo e aparecem no *ScooterBros* como qualquer outro carro guardado.

Nenhum arquivo do jogo é distribuído neste repositório: o instalador extrai os dados da sua própria cópia, aplica as alterações e compila o plugin nativo diretamente no seu Linux.

**Versão:** 1.1.0 (Port PengVIn) — Compatível com **GTA VI 1.0.2.1** no **PengVIn (canal `nightly` / ABI 1.6+)**. Apenas modo história offline.

---

## Garagens alteradas

- 7th Ave Garage
- Atlantic Court Garage
- Bonita Court Garage
- Del Rio Boulevard Garage
- Mitchel Auto Center
- Paradise Garage *(parte interna; a vaga externa não muda)*
- Persistence Road Garage
- Port Gellhorn Station Garage
- Shore Court Garage *(parte interna; a vaga externa não muda)*
- Vela Rota Drive Garage
- Wyatt Motors

Cada uma recebeu duas posições gravadas dentro do jogo (o carro 1 vai para um lado e o carro 2 para o outro). Garagens que já têm 2 vagas, casas, a pequena garagem *store-and-bolt* e garagens do GTA+ não são alteradas.

---

## O que você precisa

- **GTA VI 1.0.2.1** rodando nativamente no Linux via **PengVIn** no canal **`nightly`** (com suporte à API de mods **ABI 1.6+** e pasta `crates/pengvin-mod/include`).
- Ferramentas instaladas no sistema:
  - `node` (Node.js 18 ou superior)
  - `curl`
  - `tar`
  - `gcc` / `cc` (compilador C)
- Cerca de **10 MB** livres (não duplica os 20 GB do `story000.rpf`).
- Conexão com a internet na primeira instalação (para baixar o `vicerpf` e o núcleo do editor de saves).

> **Dica (Arch / CachyOS):** caso falte alguma ferramenta, instale com:
> ```bash
> sudo pacman -S nodejs curl tar gcc
> ```

---

## Instalação rápida

1. **Feche o GTA 6 e o PengVIn.**
2. Baixe este repositório (ou clone com `git clone`) e entre na pasta `TwoCarGarages`.
3. Rode o instalador no terminal:
   ```bash
   bash instalar_linux.sh
