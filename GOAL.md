# GOAL — agriFieldSpatial 1.0.0 Consolidated Scientific Release

**Origem (única pasta de trabalho):** `D:\Walter\R\Pacotes_criados\agriFieldSpatial`
**Versão atualizada:** `1.0.0 Consolidated Scientific Release` (API congelada 75 funções + 8 classes S7 = 83 exports)
**Código-fonte TAR final (R CMD build):** `D:\Walter\R\Pacotes_criados\agriFieldSpatial\release\agriFieldSpatial_1.0.0.tar.gz` + cópia em `_validation\builds\1.0.0\agriFieldSpatial_1.0.0.tar.gz`
**Snapshot congelado de origem:** `agriFieldSpatial_1.0.0_source_snapshot.zip` (SHA256 04c88433c97ad8c5efd97186e031dd2a57c189dffa944bedf5daad23b8ed7238) e `.tar.gz` (SHA256 effd7c2798b15b32cd6beea1197e3dfa0a2555fbeda9ce0aae09d1fb6d9dbc01)
**Repo GitHub (privado):** `https://github.com/wep69/agriFieldSpatial` (branch main)
**Site publicado:** `https://wep69.github.io/agriFieldSpatial` (via pkgdown + GitHub Pages gh-pages branch)
**Data:** 2026-09-02 | R 4.6.0 (ucrt) + Rtools45 + pandoc 3.10 + git 2.55 + gh 2.83

## Objetivo (Definition of Done)
Entregar pacote validado localmente no Windows (Gates A-F do manual VALIDACAO_LOCAL_WINDOWS_0.1.0_a_1.0.0.md:22-52), com 0 ERROR/WARNING em `R CMD check --as-cran` sobre o tarball FORMAL produzido por `R CMD build`, instalado em biblioteca limpa, com site pkgdown publicado em https://wep69.github.io/agriFieldSpatial e CI verde, sem sair da pasta de origem (subfolders).

## Princípio de execução
Trabalho SOMENTE em `D:\Walter\R\Pacotes_criados\agriFieldSpatial` com subfolders:
- `_validation\archives\` → snapshots imutáveis
- `_validation\extracted\1.0.0\agriFieldSpatial\` → árvore extraída (cópia de trabalho)
- `_validation\builds\1.0.0\` → tarball formal
- `_validation\checks\1.0.0\` → R CMD check output
- `_validation\libs\1.0.0\` → biblioteca limpa
- `_validation\logs\1.0.0\` → evidências (hashes, sessionInfo, logs)
- `_validation\tmp|scripts\` → temporários e helpers
- `release\` → tarball final publicado + SHA256SUMS
- `docs\` (ou branch gh-pages) → site pkgdown
- `.github\workflows\` → CI
- `cheatsheet\` → tutorial qmd+html fora do tarball (Rbuildignore)

## Verificação
Cada etapa só avança com evidência observável (hash, log, exit code, gh run).
