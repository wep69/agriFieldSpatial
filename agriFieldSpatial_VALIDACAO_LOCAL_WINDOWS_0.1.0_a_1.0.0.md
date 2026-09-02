# agriFieldSpatial — validação local completa no Windows

**Faixa coberta:** `0.1.0 → 0.2.0 → 0.3.0 → 0.4.0 → 0.5.0 → 0.6.0 → 0.7.0 → 0.8.0 → 0.9.0 → 1.0.0 Consolidated Scientific Release`  
**Sistema operacional:** Windows 10/11, 64 bits  
**Objetivo:** validar, em sequência e de forma reproduzível, os source snapshots congelados do `agriFieldSpatial`, culminando no tarball formal R da versão `1.0.0`.

> **Nota de nomenclatura.** Neste manual, “0.01” é interpretado como a primeira release do projeto, `0.1.0`.

---

## 1. O que significa “validar” cada versão

A validação local deve ser tratada em camadas. Um arquivo compactado somente deve ser promovido de **source snapshot congelado** para **release validada em runtime R** depois que todas as camadas aplicáveis tiverem sido executadas.

### Gate A — identidade criptográfica

Confirma que o arquivo recebido é exatamente o snapshot congelado. Deve ser executado **antes da extração**.

### Gate B — integridade estrutural independente de R

Executa o validador estático distribuído com o snapshot. Da `0.3.0` em diante, executa também os fixtures matemáticos independentes em Python.

### Gate C — validação do pacote em R

Inclui:

1. leitura e coerência de `DESCRIPTION` e `NAMESPACE`;
2. regeneração controlada da documentação roxygen;
3. execução de `testthat`;
4. execução de testes específicos dos módulos daquela versão;
5. validação de backends opcionais aplicáveis;
6. renderização das vinhetas.

### Gate D — build e check do artefato formal

O gate decisivo é:

```powershell
R CMD build agriFieldSpatial
R CMD check --as-cran agriFieldSpatial_X.Y.Z.tar.gz
```

O `check` deve ser executado **no tarball produzido por `R CMD build`**, não somente na árvore-fonte.

### Gate E — instalação limpa

O mesmo tarball validado deve ser instalado em biblioteca R nova e submetido a um smoke test.

### Gate F — registro da evidência

Arquivar logs, versões, `sessionInfo()`, SHA-256 do tarball formal, resultados de testes e eventuais justificativas para `NOTE`s.

---

# Parte I — preparação única do Windows

## 2. Ambiente recomendado em setembro de 2026

O pacote declara `R (>= 4.3.0)`. Para uma validação atual, recomenda-se utilizar a versão estável corrente de R e o toolchain Windows correspondente.

Em 2 de setembro de 2026, o CRAN distribui **R 4.6.1 para Windows**. Para R 4.5 e posteriores, inclusive R 4.6.x, o CRAN orienta usar **Rtools45**.

Páginas oficiais:

- R para Windows: `https://cran.r-project.org/bin/windows/base/`
- Rtools: `https://cran.r-project.org/bin/windows/Rtools/`

O Rtools45 deve preferencialmente permanecer no caminho padrão:

```text
C:\rtools45
```

### 2.1. Conferir R e Rtools

Abra **PowerShell** novo e execute:

```powershell
where.exe R
where.exe Rscript
R --version
Rscript --version
R CMD config CC
R CMD config CXX
R CMD config CXX17
R CMD config FC
```

Opcionalmente, dentro do R:

```r
install.packages("pkgbuild")
pkgbuild::has_build_tools(debug = TRUE)
```

Resultado esperado:

```text
TRUE
```

### 2.2. Pandoc

A renderização das vinhetas requer Pandoc. RStudio Desktop normalmente já o fornece.

No R:

```r
rmarkdown::pandoc_available()
rmarkdown::find_pandoc()
```

O primeiro comando deve retornar `TRUE` antes de validar todas as vinhetas.

---

## 3. Estrutura de diretórios recomendada

Evite OneDrive, pastas de rede, caracteres especiais e caminhos longos. Recomenda-se:

```text
D:\afs_validate\
├── archives\
├── extracted\
├── builds\
├── checks\
├── logs\
├── libs\
├── tmp\
└── scripts\
```

Criar no PowerShell:

```powershell
$Base = "D:\afs_validate"
New-Item -ItemType Directory -Force -Path `
  "$Base\archives", `
  "$Base\extracted", `
  "$Base\builds", `
  "$Base\checks", `
  "$Base\logs", `
  "$Base\libs", `
  "$Base\tmp", `
  "$Base\scripts" | Out-Null
```

Copie para `D:\afs_validate\archives` os snapshots TAR.GZ e/ou ZIP das dez versões.

---

## 4. Matriz oficial dos snapshots congelados

Os seguintes SHA-256 identificam os snapshots produzidos durante o desenvolvimento.

| Versão | Funções | S7 | Exports | Testes | Vinhetas | SHA-256 TAR.GZ | SHA-256 ZIP |
|---|---:|---:|---:|---:|---:|---|---|
| 0.1.0 | 9 | 8 | 17 | 7 | 2 | `78368143a45b7e431df2e145b473a99c9cd6c65ce076bacb83fb1a91c32e209a` | `a2d85c4cc7bd3fbf3a9392f4edc12b43cfba2cf92b93b0562cf5ca05928a170b` |
| 0.2.0 | 18 | 8 | 26 | 13 | 3 | `0b5317c6da0cfd171de09851ae4bd69f52bdcb34c4d60a2aad38cb534d268a77` | `5eabde8bcdfb5a72a18910a545175ef5dd80752bfee64b4d5536fb1204ea2b76` |
| 0.3.0 | 26 | 8 | 34 | 18 | 4 | `04b6f3985500f71ca4e5d4a5ede59ce77b18dfb72888b514394842cd0a02660b` | `11e14acccd88ca2a4fb4b27054f28862a3efa493070b98aa11ca7ddf24b9d64a` |
| 0.4.0 | 33 | 8 | 41 | 23 | 6 | `572b7d35eb4bdd69462cb9c6260e4102d11815a1a5ebe65a3416414b6aa15024` | `aff3e48ae03b679f886a334930f476e2f99e8fc8e55d0474706c8fe7f7564081` |
| 0.5.0 | 44 | 8 | 52 | 31 | 10 | `41955e8e56f2fbbd775099daacbd9460a632a265db10299e0d1fe1f1b2fcfea8` | `c32fcc0a20da221793314d8eebbeea1c0e73d4e6d5b52af1eb907e5398b113a6` |
| 0.6.0 | 52 | 8 | 60 | 36 | 12 | `bc674103939a73d1d5dc9333d024e5afd27d086ed5f9b4c0d2e6ce7cc7ce0faf` | `847710851e96e77a80c7381cae2750196820e8165be5f0e391a7eff2034402c9` |
| 0.7.0 | 62 | 8 | 70 | 45 | 14 | `a45b0564229d17e56df4595acab13b9d9c7dc3deb747bbe5a9f41a6e52b3d6be` | `1a629aefbf087e39ddb2ba5f5dcf99244f1e913926fdc27c076a6c1968f5547c` |
| 0.8.0 | 65 | 8 | 73 | 48 | 15 | `1dbe1332db6051f0372de956baaae16c89d939a619e8117d51b818b7134de669` | `3bb028e19a2f5f87983e0dff3f260939194cbb3d56d42999f7d22449eec2145b` |
| 0.9.0 | 75 | 8 | 83 | 59 | 18 | `e060aed6fe941f80a162f890c5fbe447451ea646cfc3c88a934efd2fda9b3ec9` | `d6d2c239f58f28a0c95c37d31850a0f92b2fa6f01583046707b4e43a7c044595` |
| 1.0.0 | 75 | 8 | 83 | 60 | 18 | `effd7c2798b15b32cd6beea1197e3dfa0a2555fbeda9ce0aae09d1fb6d9dbc01` | `04c88433c97ad8c5efd97186e031dd2a57c189dffa944bedf5daad23b8ed7238` |

Para 1.0.0, a árvore inclui ainda **10 datasets simulados congelados**.

> Se qualquer hash divergir, interrompa a validação. Não use aquele arquivo como baseline da versão correspondente.

---

## 5. Verificar todos os hashes no PowerShell

Exemplo individual:

```powershell
Get-FileHash `
  "D:\afs_validate\archives\agriFieldSpatial_1.0.0_source_snapshot.zip" `
  -Algorithm SHA256
```

Ou para todos:

```powershell
Get-ChildItem "D:\afs_validate\archives\agriFieldSpatial_*_source_snapshot.*" |
  Get-FileHash -Algorithm SHA256 |
  Sort-Object Path |
  Format-Table Algorithm, Hash, Path -AutoSize
```

Salve a saída:

```powershell
Get-ChildItem "D:\afs_validate\archives\agriFieldSpatial_*_source_snapshot.*" |
  Get-FileHash -Algorithm SHA256 |
  Sort-Object Path |
  Out-File "D:\afs_validate\logs\snapshot_hashes_before_validation.txt"
```

---

## 6. Instalar dependências R

### 6.1. Núcleo obrigatório

No R:

```r
options(repos = c(CRAN = "https://cloud.r-project.org"))

core <- c(
  "S7", "cli", "digest", "ggplot2", "Matrix", "rlang",
  "tibble", "vctrs",
  "testthat", "knitr", "rmarkdown", "roxygen2", "pkgbuild", "pkgload", "jsonlite"
)

install.packages(core)
```

### 6.2. Conjunto opcional completo para validar a 1.0.0

Para evitar interromper a sequência a cada versão, pode-se instalar de uma vez o conjunto completo de `Suggests`:

```r
optional <- c(
  "boot", "emmeans", "desplot", "DHARMa", "FielDHub", "flextable",
  "FieldSimR", "future", "future.apply", "geoR", "georob", "gstat",
  "glmmTMB", "lme4", "mgcv", "nlme", "reticulate", "sf", "SpATS",
  "sommer", "spBayes", "spNNGP", "spdep", "statgenSTA", "terra"
)

install.packages(optional)
```

### 6.3. INLA

O `DESCRIPTION` da 1.0.0 declara o repositório adicional oficial. Instale separadamente:

```r
install.packages(
  "INLA",
  repos = c(
    CRAN = "https://cloud.r-project.org",
    INLA = "https://inla.r-inla-download.org/R/stable"
  ),
  dependencies = TRUE
)
```

Teste:

```r
packageVersion("INLA")
```

### 6.4. PyMC é Tier 3, opcional

Não é necessário para validar o núcleo R. Se desejar validar a rota PyMC:

```powershell
py -0p
py -m venv D:\afs_validate\py-afs
D:\afs_validate\py-afs\Scripts\python.exe -m pip install --upgrade pip
D:\afs_validate\py-afs\Scripts\python.exe -m pip install numpy pandas scipy pymc arviz
```

Depois, no R:

```r
reticulate::use_python(
  "D:/afs_validate/py-afs/Scripts/python.exe",
  required = TRUE
)
reticulate::py_config()
```

---

## 7. Python para reproduzir os gates matemáticos independentes

Os scripts de `0.3.0+` utilizam NumPy e, em alguns casos, pandas e SciPy.

```powershell
py -m pip install --upgrade pip
py -m pip install numpy pandas scipy
```

Confirmar:

```powershell
py -c "import numpy,pandas,scipy; print(numpy.__version__, pandas.__version__, scipy.__version__)"
```

Python é usado aqui para **reproduzir os gates independentes congelados**, não como dependência obrigatória do pacote R.

---

# Parte II — procedimento padrão para cada versão

## 8. Extrair cada versão em diretório próprio

Prefira o ZIP no Windows para inspeção manual. Mantenha o TAR.GZ intacto para comparação criptográfica.

Exemplo para 0.5.0:

```powershell
$V = "0.5.0"
$Dest = "D:\afs_validate\extracted\$V"
Remove-Item $Dest -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force -Path $Dest | Out-Null
Expand-Archive `
  "D:\afs_validate\archives\agriFieldSpatial_${V}_source_snapshot.zip" `
  -DestinationPath $Dest
```

O diretório esperado é:

```text
D:\afs_validate\extracted\0.5.0\agriFieldSpatial
```

---

## 9. Nunca validar modificando o único snapshot

Faça toda a validação em uma **cópia extraída**. Não altere o arquivo ZIP/TAR.GZ original.

Antes de `roxygen2::roxygenise()` ou qualquer correção experimental, confirme que está dentro de `extracted\<versão>` e não em `archives`.

---

## 10. Gate estático distribuído com o snapshot

Em todas as versões:

```powershell
Set-Location "D:\afs_validate\extracted\0.5.0\agriFieldSpatial"
py .\tools\static_validate.py
```

Na 1.0.0 execute também o validador consolidado:

```powershell
py .\tools\static_validate_1.0.0.py
```

Resultado obrigatório:

```text
STATIC VALIDATION: PASS
```

---

## 11. Gate numérico independente

A partir de `0.3.0`, execute o fixture correspondente à própria versão.

Exemplo:

```powershell
py .\tools\numerical_fixture_check_0.5.0.py
```

Resultado obrigatório:

```text
INDEPENDENT NUMERICAL CHECK: PASS
```

Na `1.0.0`, execute primeiro os fixtures históricos e finalmente o consolidado:

```powershell
py .\tools\numerical_fixture_check_0.3.0.py
py .\tools\numerical_fixture_check_0.4.0.py
py .\tools\numerical_fixture_check_0.5.0.py
py .\tools\numerical_fixture_check_0.6.0.py
py .\tools\numerical_fixture_check_0.7.0.py
py .\tools\numerical_fixture_check_0.8.0.py
py .\tools\numerical_fixture_check_0.9.0.py
py .\tools\numerical_fixture_check_1.0.0.py
```

Todos devem terminar em `PASS`.

---

## 12. Conferir versão e exports antes de carregar o pacote

Dentro da árvore da versão:

```powershell
Rscript -e "d <- read.dcf('DESCRIPTION'); print(d[,c('Package','Version')])"
```

Contar exports:

```powershell
Rscript -e "x <- readLines('NAMESPACE'); cat(sum(grepl('^export\\(', x)), '\n')"
```

Compare com a matriz da seção 4.

---

## 13. Regenerar roxygen em uma cópia de trabalho

Dentro do R:

```r
setwd("D:/afs_validate/extracted/0.5.0/agriFieldSpatial")
roxygen2::roxygenise(".")
```

Depois confira novamente:

```r
ns <- readLines("NAMESPACE")
sum(grepl("^export\\(", ns))
```

Mudanças de formatação decorrentes de uma versão nova do roxygen devem ser inspecionadas. **Alteração de assinatura pública, alias, export ou semântica é bloqueadora.**

---

## 14. Executar a suíte R completa

Método recomendado:

```r
setwd("D:/afs_validate/extracted/0.5.0/agriFieldSpatial")
testthat::test_local(".", reporter = "progress")
```

Se quiser executar arquivos isolados depois que o namespace estiver carregado:

```r
pkgload::load_all(".", quiet = TRUE)
testthat::test_dir("tests/testthat", reporter = "progress")
```

Critério:

- **0 failures**;
- **0 errors**;
- warnings somente quando explicitamente testados/esperados;
- skips de backend opcional devem ser registrados e posteriormente executados em uma estação onde o backend esteja instalado, se a meta for validação científica completa.

---

## 15. Renderizar vinhetas

```r
setwd("D:/afs_validate/extracted/0.5.0/agriFieldSpatial")
vigs <- list.files("vignettes", pattern = "[.]Rmd$", full.names = TRUE)
for (f in vigs) {
  message("Rendering: ", basename(f))
  rmarkdown::render(f, quiet = FALSE)
}
```

Confirme:

1. nenhuma referência bibliográfica ausente;
2. nenhuma função planejada apresentada como implementada naquela versão;
3. nenhum bloco pesado é recomputado indevidamente apenas para gerar documentação;
4. figuras e tabelas aparecem completas;
5. a central e as focadas mantêm coerência com a API da versão.

---

## 16. Build formal R

Faça o build a partir do diretório pai:

```powershell
Set-Location "D:\afs_validate\extracted\0.5.0"
R CMD build agriFieldSpatial
```

Resultado esperado:

```text
agriFieldSpatial_0.5.0.tar.gz
```

Mova uma cópia para:

```text
D:\afs_validate\builds\0.5.0\
```

---

## 17. R CMD check --as-cran

```powershell
New-Item -ItemType Directory -Force "D:\afs_validate\checks\0.5.0" | Out-Null
Set-Location "D:\afs_validate\checks\0.5.0"
R CMD check --as-cran "D:\afs_validate\builds\0.5.0\agriFieldSpatial_0.5.0.tar.gz"
```

Leia sempre:

```text
agriFieldSpatial.Rcheck\00check.log
```

Critério de aprovação:

- **0 ERROR** obrigatório;
- **0 WARNING** obrigatório para promoção da release;
- todo `NOTE` deve ser investigado e documentado;
- objetivo final recomendado: `Status: OK` ou ausência de `ERROR/WARNING` com somente NOTE plenamente justificável.

---

## 18. Instalação em biblioteca limpa

Crie uma biblioteca própria por versão:

```powershell
New-Item -ItemType Directory -Force "D:\afs_validate\libs\0.5.0" | Out-Null
```

Instale:

```powershell
R CMD INSTALL `
  --library="D:\afs_validate\libs\0.5.0" `
  "D:\afs_validate\builds\0.5.0\agriFieldSpatial_0.5.0.tar.gz"
```

Smoke test:

```powershell
Rscript -e ".libPaths(c('D:/afs_validate/libs/0.5.0', .libPaths())); library(agriFieldSpatial); stopifnot(as.character(packageVersion('agriFieldSpatial')) == '0.5.0'); print(afs_capabilities())"
```

---

## 19. Registrar SHA-256 do tarball formal R

O tarball gerado por `R CMD build` é outro artefato. Ele terá hash próprio e **não deve ser confundido com o source snapshot produzido durante a construção assistida**.

```powershell
Get-FileHash `
  "D:\afs_validate\builds\0.5.0\agriFieldSpatial_0.5.0.tar.gz" `
  -Algorithm SHA256 |
  Out-File "D:\afs_validate\logs\R_build_SHA256_0.5.0.txt"
```

---

## 20. Arquivar o ambiente de cada versão

No R:

```r
writeLines(capture.output(sessionInfo()), "sessionInfo_0.5.0.txt")

ip <- installed.packages()[, c("Package", "Version")]
write.csv(ip, "installed_packages_0.5.0.csv", row.names = FALSE)
```

Registre também:

```powershell
R --version > D:\afs_validate\logs\R_version_0.5.0.txt
R CMD config CC >> D:\afs_validate\logs\R_version_0.5.0.txt
R CMD config CXX >> D:\afs_validate\logs\R_version_0.5.0.txt
py --version > D:\afs_validate\logs\Python_version_0.5.0.txt
```

---

# Parte III — validação incremental por versão

## 21. Versão 0.1.0 — foundations

### Escopo que deve funcionar

- `afs_data()`
- `afs_layout()`
- `afs_design()`
- `afs_roles()`
- `afs_validate()`
- `afs_plan()`
- `afs_capabilities()`
- `afs_doctor()`
- `afs_field_map()`

### Estrutura esperada

- 9 funções públicas;
- 8 classes S7;
- 17 exports;
- 7 arquivos de testes;
- 2 vinhetas.

### Gates específicos

```powershell
py .\tools\static_validate.py
```

No R, além da suíte completa, rode explicitamente:

```r
files <- c(
  "test-data.R",
  "test-layout.R",
  "test-design.R",
  "test-validate.R",
  "test-plan.R",
  "test-capabilities.R",
  "test-plot-field.R"
)
for (f in files) testthat::test_file(file.path("tests/testthat", f))
```

### Verificações científicas

- IDs de parcela únicos;
- coerência row/column e x/y;
- buracos declarados do campo;
- fixed/random sem conflito semântico;
- posto/alias da matriz bloco + alvo;
- entrada `sf` preservando metadados quando aplicável;
- `afs_doctor()` distinguindo recurso implementado de backend apenas instalado.

### Critério de aprovação

Promova `0.1.0` somente depois de `R CMD check --as-cran` e instalação limpa do tarball produzido localmente.

---

## 22. Versão 0.2.0 — baseline e diagnóstico espacial exploratório

### Novas capacidades

- `afs_fit_classical()`
- `afs_fit_mixed()`
- `afs_fit_baseline()`
- `afs_heatmap()`
- `afs_neighbor_map()`
- `afs_moran()`
- `afs_trend()`
- `afs_residual_map()`
- `afs_spatial_signal()`

### Estrutura esperada

- 18 funções;
- 8 classes;
- 26 exports;
- 13 testes;
- 3 vinhetas.

### Testes prioritários

```r
files <- c(
  "test-fit-baseline.R",
  "test-plot-residuals.R",
  "test-moran.R",
  "test-neighbors.R",
  "test-trend.R",
  "test-spatial-signal.R"
)
for (f in files) testthat::test_file(file.path("tests/testthat", f))
```

### Verificações científicas

- equivalência do baseline clássico com `lm` quando apropriado;
- modelo misto respeitando bloco/unidade experimental;
- resíduos alinhados às parcelas corretas;
- vizinhança rook/queen;
- Moran reproduzível;
- tendência conhecida recuperada;
- tratamento quantitativo do baseline automático tratado categoricamente por padrão;
- `afs_spatial_signal()` continua exploratório e não deve antecipar ajuste formal de variograma.

---

## 23. Versão 0.3.0 — variografia, anisotropia e ranking

### Novas capacidades

- `afs_variogram()`
- `afs_variogram_directional()`
- `afs_variogram_cloud()`
- `afs_variogram_candidates()`
- `afs_variogram_fit()`
- `afs_variogram_nested()`
- `afs_anisotropy()`
- `afs_variogram_rank()`

### Estrutura esperada

- 26 funções;
- 34 exports;
- 18 testes;
- 24 manuais Rd;
- 4 vinhetas.

### Gate numérico

```powershell
py .\tools\numerical_fixture_check_0.3.0.py
```

### Testes prioritários

```r
files <- c(
  "test-variogram-empirical.R",
  "test-variogram-fit.R",
  "test-variogram-models.R",
  "test-variogram-rank.R",
  "test-anisotropy.R"
)
for (f in files) testthat::test_file(file.path("tests/testthat", f))
```

### Verificações científicas

- Matheron;
- Cressie-Hawkins;
- cloud preservando identidade dos pares;
- direção e tolerância angular;
- anisotropia conhecida;
- registry de famílias;
- modelos aninhados;
- restrições de parâmetros;
- AICc/BIC somente quando likelihoods forem comparáveis;
- WLS/OLS não comparados diretamente com likelihood;
- Pareto/equivalência quando não houver vencedor defensável;
- nenhuma função pública de kriging deve aparecer prematuramente.

---

## 24. Versão 0.4.0 — kriging e ajuste geoestatístico

### Novas capacidades

- `afs_krige()`
- `afs_krige_cv()`
- `afs_krige_surface()`
- `afs_krige_block()`
- `afs_regression_krige()`
- `afs_cokrige()`
- `afs_fit_geostat()`

### Estrutura esperada

- 33 funções;
- 41 exports;
- 23 testes;
- 29 Rd;
- 6 vinhetas.

### Gate numérico

```powershell
py .\tools\numerical_fixture_check_0.4.0.py
```

### Testes prioritários

```r
files <- c(
  "test-kriging.R",
  "test-kriging-cv.R",
  "test-regression-kriging.R",
  "test-cokriging.R",
  "test-fit-geostat.R"
)
for (f in files) testthat::test_file(file.path("tests/testthat", f))
```

### Backends a validar

```r
c("gstat", "geoR", "nlme", "georob")
```

### Verificações científicas

- ordinary/simple/universal kriging;
- soma dos pesos e restrições de não viés;
- block kriging;
- latent versus residual kriging variance;
- LOO/k-fold/spatial-block CV;
- ML/REML quando comparáveis;
- regression kriging separando média modelada e processo residual;
- bloqueio de kriging da resposta bruta quando há estrutura experimental declarada;
- cokriging apenas com LMC admissível.

---

## 25. Versão 0.5.0 — modelos espaciais de ensaio

### Novas capacidades

- `afs_fit_rowcol()`
- `afs_fit_ar1()`
- `afs_ar1xar1()`
- `afs_fit_ar1xar1()`
- `afs_ar1xar1_profile()`
- `afs_ar1xar1_diagnose()`
- `afs_fit_spats()`
- `afs_spatial_trend()`
- `afs_effective_dimension()`
- `afs_fit_spde()`
- `afs_fit_spatial_glmm()`

### Estrutura esperada

- 44 funções;
- 52 exports;
- 31 testes;
- 38 Rd;
- 10 vinhetas.

### Gate numérico

```powershell
py .\tools\numerical_fixture_check_0.5.0.py
```

### Testes prioritários

```r
files <- c(
  "test-fit-rowcol.R",
  "test-fit-ar1.R",
  "test-ar1xar1-spec.R",
  "test-fit-ar1xar1.R",
  "test-fit-spats.R",
  "test-fit-spde.R",
  "test-fit-spatial-glmm.R",
  "test-extract-spatial.R"
)
for (f in files) testthat::test_file(file.path("tests/testthat", f))
```

### Backends

- `lme4`
- `nlme`
- `sommer`
- `SpATS`
- `glmmTMB`
- `INLA`

### Verificações científicas

- regularidade necessária para AR1 discreto;
- malha completa/holes no AR1×AR1;
- produto de Kronecker na ordem correta;
- profile-REML e soluções de fronteira;
- `SpATS` SAP/PSANOVA;
- decomposição correta dos componentes `pfit`;
- effective dimension somente onde o backend define quantidade compatível;
- SPDE Tier 2;
- estruturas experimentais de `glmmTMB` não reclassificadas como Tier 1;
- binomial agregada não aceita silenciosamente em rota que suporta apenas binário.

---

## 26. Versão 0.6.0 — comparação, ganho de precisão e inferência genética

### Novas capacidades

- `afs_compare()`
- `afs_precision_gain()`
- `afs_blue()`
- `afs_blup()`
- `afs_pev()`
- `afs_sed()`
- `afs_heritability()`
- `afs_rank_stability()`

### Estrutura esperada

- 52 funções;
- 60 exports;
- 36 testes;
- 42 Rd;
- 12 vinhetas.

### Gate numérico

```powershell
py .\tools\numerical_fixture_check_0.6.0.py
```

### Testes prioritários

```r
files <- c(
  "test-compare.R",
  "test-precision-gain.R",
  "test-genetic-estimands.R",
  "test-heritability.R",
  "test-rank-stability.R"
)
for (f in files) testthat::test_file(file.path("tests/testthat", f))
```

### Verificações científicas

- scorecard não é leaderboard;
- critérios ausentes não favorecem candidato;
- Pareto/equivalência;
- baseline não espacial pode ser mantido;
- BLUE versus BLUP;
- PEV marginal versus condicional;
- SED com covariância completa quando disponível;
- reliability;
- generalized heritability e Cullis explicitamente identificadas;
- nenhum PEV/SED fabricado para backend que não suporta a quantidade.

---

## 27. Versão 0.7.0 — influência, análise resistente e bootstrap espacial

### Novas capacidades

- `afs_influence()`
- `afs_outlier()`
- `afs_local_anomaly()`
- `afs_spatial_residuals()`
- `afs_robust_sensitivity()`
- `afs_bootstrap()`
- `afs_variogram_boot()`
- `afs_model_boot()`
- `afs_precision_boot()`
- `afs_rank_boot()`

### Estrutura esperada

- 62 funções;
- 70 exports;
- 45 testes;
- 52 Rd;
- 14 vinhetas.

### Gate numérico

```powershell
py .\tools\numerical_fixture_check_0.7.0.py
```

### Testes prioritários

```r
files <- c(
  "test-influence.R",
  "test-local-anomaly.R",
  "test-spatial-residuals.R",
  "test-robust.R",
  "test-bootstrap.R",
  "test-bootstrap-variogram.R",
  "test-bootstrap-model.R",
  "test-bootstrap-precision.R",
  "test-bootstrap-rank.R"
)
for (f in files) testthat::test_file(file.path("tests/testthat", f))
```

### Backends

- `georob`
- `DHARMa`
- `spdep`
- `boot`
- `future`
- `future.apply`

### Verificações científicas

- influente não significa inválido;
- local Moran com valores ausentes;
- edge plots;
- análise resistente como sensibilidade, não substituição automática;
- bootstrap paramétrico, condicional espacial, spatial-block e design-cluster;
- iid de parcelas não vira padrão silenciosamente;
- replicações falhas entram na contabilidade;
- frequências `attempted` e `successful` separadas;
- ganho de precisão bootstrap pareado;
- probabilidade top-k de ranking.

---

## 28. Versão 0.8.0 — camada Bayesiana espacial

### Novas capacidades

- `afs_bayes_spde()`
- `afs_bayes_ar1xar1()`
- `afs_bayes_mcmc()`

### Estrutura esperada

- 65 funções;
- 73 exports;
- 48 testes;
- 55 Rd;
- 15 vinhetas.

### Gate numérico

```powershell
py .\tools\numerical_fixture_check_0.8.0.py
```

### Testes prioritários

```r
files <- c(
  "test-bayes-spde.R",
  "test-bayes-ar1xar1.R",
  "test-bayes-mcmc.R"
)
for (f in files) testthat::test_file(file.path("tests/testthat", f))
```

### Backends

- `INLA`
- `spBayes`
- `spNNGP`
- opcional Tier 3: `reticulate` + PyMC

### Verificações científicas

- prior PC de range e sigma;
- AR1×AR1 separável, não soma aditiva row + col;
- ordem do Kronecker coerente com indexação do campo;
- Jacobiano do prior Fisher-z;
- normalização log-sum-exp;
- células Bayesianas falhas permanecem no ledger;
- warmup realmente removido dos summaries;
- bootstrap frequency nunca rotulada como posterior probability;
- MCMC exige priors, starting e tuning compatíveis com o backend.

---

## 29. Versão 0.9.0 — simulação, poder e delineamento futuro

### Novas capacidades

- `afs_simulate()`
- `afs_simulate_field()`
- `afs_simulate_spatial()`
- `afs_simulate_design()`
- `afs_power()`
- `afs_design_candidates()`
- `afs_design_evaluate()`
- `afs_design_recommend()`
- `afs_workflow()`
- `afs_report()`

### Estrutura esperada

- 75 funções;
- 83 exports;
- 59 testes;
- 65 Rd;
- 18 vinhetas.

### Gate numérico

```powershell
py .\tools\numerical_fixture_check_0.9.0.py
```

### Testes prioritários

```r
files <- c(
  "test-simulate.R",
  "test-simulate-field.R",
  "test-simulate-spatial.R",
  "test-simulate-design.R",
  "test-power.R",
  "test-design-target.R",
  "test-design-candidates.R",
  "test-design-evaluate.R",
  "test-design-recommend.R",
  "test-workflow.R",
  "test-report.R"
)
for (f in files) testthat::test_file(file.path("tests/testthat", f))
```

### Backends

- `FieldSimR`
- `FielDHub`
- `flextable` para reporting quando requerido

### Verificações científicas

- truth state armazenado;
- seeds reproduzíveis;
- geração de delineamento não cria resposta observada;
- MCSE;
- falhas entram no denominador;
- `paired_truth = TRUE` usa a mesma verdade para todos os candidatos;
- restrições de viabilidade aplicadas antes da decisão;
- Pareto/minimax;
- weighted utility somente com pesos explicitamente fornecidos;
- workflow não inventa um estimador novo;
- relatório não recomputa análises pesadas.

---

## 30. Versão 1.0.0 — Consolidated Scientific Release

### Regra central

A 1.0.0 **não adiciona novo estimador**. Ela congela e consolida a API 0.9.0.

### Estrutura esperada

- 75 funções;
- 8 classes S7;
- 83 exports;
- 71 arquivos R;
- 60 testes;
- 65 manuais Rd;
- 18 vinhetas;
- 10 datasets simulados de ensino/validação.

### Datasets obrigatórios

```text
afs_wheat_grid
afs_maize_rcbd
afs_soy_augmented
afs_cotton_anisotropy
afs_horticulture_irregular
afs_no_spatial_signal
afs_ar1xar1_truth
afs_matern_truth
afs_influence_case
afs_design_history
```

### Gates Python completos

```powershell
py .\tools\static_validate.py
py .\tools\static_validate_1.0.0.py
py .\tools\numerical_fixture_check_0.3.0.py
py .\tools\numerical_fixture_check_0.4.0.py
py .\tools\numerical_fixture_check_0.5.0.py
py .\tools\numerical_fixture_check_0.6.0.py
py .\tools\numerical_fixture_check_0.7.0.py
py .\tools\numerical_fixture_check_0.8.0.py
py .\tools\numerical_fixture_check_0.9.0.py
py .\tools\numerical_fixture_check_1.0.0.py
```

Todos devem finalizar em `PASS`.

### Teste de release

```r
testthat::test_file("tests/testthat/test-release-1.0.0.R")
```

Depois execute a suíte completa:

```r
testthat::test_dir("tests/testthat", reporter = "progress")
```

### Validar ledger de API

```r
library(jsonlite)
ledger <- jsonlite::read_json(
  "inst/validation/API_SIGNATURES_1.0.0.json",
  simplifyVector = TRUE
)
str(ledger)
```

A superfície deve continuar idêntica semanticamente à API congelada da 0.9.0.

### Validar manifesto dos dez datasets

```r
manifest <- read.csv(
  "inst/validation/TEACHING_DATA_MANIFEST_1.0.0.csv",
  stringsAsFactors = FALSE
)
stopifnot(nrow(manifest) == 10L)
print(manifest)
```

Confirme row count, seed, papel científico e hash de cada fixture.

### Precomputação das vinhetas pesadas

Somente depois de validar os respectivos backends:

```r
source("tools/precompute_heavy_vignettes.R")
```

Consulte também:

```text
inst/validation/PRECOMPUTATION_PROTOCOL_1.0.0.md
```

### Renderizar as 18 vinhetas

```r
vigs <- list.files("vignettes", pattern = "[.]Rmd$", full.names = TRUE)
stopifnot(length(vigs) == 18L)
for (f in vigs) rmarkdown::render(f, quiet = FALSE)
```

### Build formal final

```powershell
Set-Location D:\afs_validate\extracted\1.0.0
R CMD build agriFieldSpatial
```

O arquivo esperado é:

```text
agriFieldSpatial_1.0.0.tar.gz
```

### Check final

```powershell
New-Item -ItemType Directory -Force D:\afs_validate\checks\1.0.0 | Out-Null
Set-Location D:\afs_validate\checks\1.0.0
R CMD check --as-cran D:\afs_validate\extracted\1.0.0\agriFieldSpatial_1.0.0.tar.gz
```

### Instalação limpa final

```powershell
New-Item -ItemType Directory -Force D:\afs_validate\libs\1.0.0 | Out-Null
R CMD INSTALL `
  --library=D:\afs_validate\libs\1.0.0 `
  D:\afs_validate\extracted\1.0.0\agriFieldSpatial_1.0.0.tar.gz
```

Smoke test:

```powershell
Rscript -e ".libPaths(c('D:/afs_validate/libs/1.0.0', .libPaths())); library(agriFieldSpatial); stopifnot(packageVersion('agriFieldSpatial') == '1.0.0'); stopifnot(length(getNamespaceExports('agriFieldSpatial')) == 83L); print(afs_capabilities())"
```

---

# Parte IV — matriz de dependências por etapa

## 31. Backends que devem ser introduzidos progressivamente

| Versão | Backends/recursos que merecem validação adicional |
|---|---|
| 0.1.0 | `sf`, visualização e interoperabilidade básica |
| 0.2.0 | `lme4`, `nlme`, `sommer`, vizinhança/diagnóstico |
| 0.3.0 | `gstat`, `geoR` para variografia/paridade |
| 0.4.0 | `gstat`, `geoR`, `nlme`, `georob` para kriging/geostatística |
| 0.5.0 | `lme4`, `nlme`, `sommer`, `SpATS`, `glmmTMB`, `INLA` |
| 0.6.0 | `emmeans`, backends genéticos/PEV já habilitados |
| 0.7.0 | `georob`, `DHARMa`, `spdep`, `boot`, `future`, `future.apply` |
| 0.8.0 | `INLA`, `spBayes`, `spNNGP`, opcional PyMC/reticulate |
| 0.9.0 | `FieldSimR`, `FielDHub`, `flextable` |
| 1.0.0 | conjunto completo, de forma integrada |

A ausência de um backend opcional pode gerar `skip`, mas uma **validação científica completa da versão que anuncia aquele backend deve ser repetida com ele instalado**.

---

# Parte V — estratégia prática para validar as dez versões

## 32. Ordem recomendada

Execute estritamente:

```text
0.1.0
  ↓
0.2.0
  ↓
0.3.0
  ↓
0.4.0
  ↓
0.5.0
  ↓
0.6.0
  ↓
0.7.0
  ↓
0.8.0
  ↓
0.9.0
  ↓
1.0.0
```

Não use a 1.0.0 como substituto da validação histórica se o objetivo é demonstrar que **cada incremento funcionava quando foi introduzido**.

---

## 33. Validação em duas passagens

### Passagem 1 — rápida, todas as versões

Para cada snapshot:

1. SHA-256;
2. extração;
3. `static_validate.py`;
4. fixture numérico da versão, se houver;
5. contagem de exports;
6. suíte `testthat` completa;
7. build;
8. `R CMD check --as-cran`;
9. instalação limpa.

Só prossiga se a versão atual passar.

### Passagem 2 — científica completa

Depois que todas passarem estruturalmente:

- 0.3/0.4: paridade gstat/geoR;
- 0.5: SpATS, sommer, glmmTMB, INLA;
- 0.6: BLUE/BLUP/PEV/SED/herdabilidade;
- 0.7: robust/boot/DHARMa/spdep;
- 0.8: INLA + MCMC especializados;
- 0.9: FieldSimR/FielDHub + paired truth;
- 1.0: workflows integrados e todas as 18 vinhetas.

Essa abordagem reduz o custo de diagnóstico quando ocorre uma falha.

---

# Parte VI — classificação de falhas

## 34. Falha de integridade

Exemplos:

- SHA diferente;
- ZIP corrompido;
- arquivo ausente.

**Ação:** pare. Reobtenha o snapshot. Não corrija manualmente.

## 35. Falha de ambiente

Exemplos:

- `Rtools` ausente;
- `Pandoc` indisponível;
- pacote Suggests não instalado;
- INLA/Python ausente.

**Ação:** corrigir o ambiente e repetir. Não modificar o código do pacote.

## 36. Falha de compatibilidade de backend

Exemplo: uma mudança recente em `glmmTMB`, `SpATS` ou `INLA` altera uma API.

**Ação:**

1. registrar versão do backend;
2. confirmar se a falha está no adapter ou no backend;
3. não alterar o snapshot histórico;
4. documentar a incompatibilidade;
5. corrigir apenas em uma futura patch release do pacote.

## 37. Falha científica/numerical

Exemplos:

- PEV negativa fora de tolerância;
- soma de pesos do kriging incorreta;
- anisotropia conhecida não recuperada;
- paired truth quebrado;
- frequência de seleção usando denominador errado.

**Ação:** versão não aprovada. Não promova o tarball.

## 38. Falha somente documental

Exemplos:

- link quebrado;
- vignette não renderiza;
- `Rd` fora de sincronia;
- citation key ausente.

Também é bloqueadora de release. Corrigir implica nova versão/novo freeze se a árvore já estava criptograficamente congelada.

---

# Parte VII — critérios formais de aprovação

## 39. Checklist obrigatório por versão

- [ ] SHA-256 do source snapshot confere.
- [ ] Snapshot extraído em caminho limpo.
- [ ] `DESCRIPTION` contém a versão correta.
- [ ] número de exports confere com a matriz.
- [ ] `STATIC VALIDATION: PASS`.
- [ ] fixture numérico da versão = `PASS`, quando aplicável.
- [ ] roxygen executado e assinatura pública preservada.
- [ ] todos os testes R passam.
- [ ] testes específicos do módulo passam.
- [ ] backends obrigatórios/selecionados passam.
- [ ] vinhetas renderizam.
- [ ] `R CMD build` produz o tarball esperado.
- [ ] `R CMD check --as-cran` no tarball: 0 ERROR, 0 WARNING.
- [ ] NOTE(s), se houver, foram avaliados e documentados.
- [ ] tarball instala em biblioteca limpa.
- [ ] smoke test da versão passa.
- [ ] `sessionInfo()` arquivado.
- [ ] versões dos backends arquivadas.
- [ ] SHA-256 do tarball formal R arquivado.

---

## 40. Checklist adicional da 1.0.0

- [ ] 83 exports.
- [ ] 75 funções públicas.
- [ ] 8 classes S7.
- [ ] 10 datasets congelados.
- [ ] 60 arquivos de testes presentes.
- [ ] 18 vinhetas presentes.
- [ ] `test-release-1.0.0.R` passa.
- [ ] fixtures 0.3–0.9 rerodados e passam.
- [ ] fixture consolidado 1.0.0 passa.
- [ ] `API_SIGNATURES_1.0.0.json` coerente.
- [ ] `FUNCTION_REGISTRY_1.0.0.csv` íntegro.
- [ ] `VALIDATION_MATRIX_1.0.0.csv` íntegra.
- [ ] `TEACHING_DATA_MANIFEST_1.0.0.csv` confere.
- [ ] precomputação pesada executada somente depois dos backends passarem.
- [ ] todas as 18 vinhetas renderizam.
- [ ] workflow integrado termina sem erro.
- [ ] relatório não recomputa inferência pesada.
- [ ] tarball final 1.0.0 passa `R CMD check --as-cran`.
- [ ] instalação limpa 1.0.0 passa.

---

# Parte VIII — logs e organização da evidência

## 41. Estrutura sugerida por versão

```text
D:\afs_validate\logs\1.0.0\
├── 01_snapshot_sha256.txt
├── 02_static_validation.txt
├── 03_numerical_validation.txt
├── 04_roxygen.txt
├── 05_testthat.txt
├── 06_backend_tests.txt
├── 07_vignettes.txt
├── 08_R_CMD_build.txt
├── 09_R_CMD_check.txt
├── 10_install_clean.txt
├── 11_smoke_test.txt
├── 12_sessionInfo.txt
├── 13_installed_packages.csv
└── 14_R_built_tarball_SHA256.txt
```

Faça o mesmo para 0.1.0–0.9.0.

---

## 42. Capturar logs PowerShell

Exemplo:

```powershell
R CMD check --as-cran D:\afs_validate\builds\1.0.0\agriFieldSpatial_1.0.0.tar.gz `
  *>&1 | Tee-Object D:\afs_validate\logs\1.0.0\09_R_CMD_check.txt
```

Para fixture Python:

```powershell
py .\tools\numerical_fixture_check_1.0.0.py `
  *>&1 | Tee-Object D:\afs_validate\logs\1.0.0\03_numerical_validation.txt
```

---

# Parte IX — validação rigorosa versus validação prática

## 43. Modo prático

Pode-se usar uma biblioteca compartilhada de dependências e uma biblioteca limpa apenas para a instalação final de cada `agriFieldSpatial`.

É adequado para diagnóstico rápido e para uma máquina de desenvolvimento.

## 44. Modo rigoroso

Para documentação científica/release:

1. crie biblioteca R separada por versão;
2. registre cada pacote instalado;
3. mantenha arquivos compactados originais imutáveis;
4. execute checks em diretórios separados;
5. não sobrescreva tarballs formais;
6. registre hashes e `sessionInfo()`;
7. se possível, repita a 1.0.0 numa segunda máquina Windows.

---

# Parte X — comandos finais da 1.0.0 em bloco

## 45. Sequência resumida final

```powershell
# 1. Integridade
Get-FileHash D:\afs_validate\archives\agriFieldSpatial_1.0.0_source_snapshot.zip -Algorithm SHA256

# 2. Extrair
Remove-Item D:\afs_validate\extracted\1.0.0 -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force D:\afs_validate\extracted\1.0.0 | Out-Null
Expand-Archive `
  D:\afs_validate\archives\agriFieldSpatial_1.0.0_source_snapshot.zip `
  D:\afs_validate\extracted\1.0.0

# 3. Gates independentes
Set-Location D:\afs_validate\extracted\1.0.0\agriFieldSpatial
py .\tools\static_validate.py
py .\tools\static_validate_1.0.0.py
py .\tools\numerical_fixture_check_1.0.0.py

# 4. Testes R
Rscript -e "testthat::test_dir('tests/testthat', reporter='progress')"

# 5. Build
Set-Location D:\afs_validate\extracted\1.0.0
R CMD build agriFieldSpatial

# 6. Check do tarball
R CMD check --as-cran .\agriFieldSpatial_1.0.0.tar.gz

# 7. Hash do artefato formal
Get-FileHash .\agriFieldSpatial_1.0.0.tar.gz -Algorithm SHA256
```

Depois execute a instalação em biblioteca limpa e arquive todos os logs.

---

# Parte XI — definição do estado final

## 46. Estados que devem ser usados no registro do projeto

### `source snapshot verified`

Hash, integridade e gates independentes passaram, mas o runtime R ainda não foi validado.

### `R runtime validated`

`testthat`, backends essenciais, vinhetas e smoke tests passaram localmente.

### `R tarball validated`

O **tarball formal de `R CMD build`** passou `R CMD check --as-cran`.

### `Consolidated Scientific Release — locally validated`

Para a `1.0.0`, use esta designação somente quando:

1. todos os gates 1.0.0 passarem;
2. a instalação limpa funcionar;
3. os backends científicos escolhidos forem testados;
4. os logs e hashes estiverem arquivados.

---

# Parte XII — recomendação operacional

## 47. Sequência recomendada na prática

Para não transformar a validação em um único processo difícil de depurar:

1. valide 0.1.0 e arquive seus logs;
2. valide 0.2.0;
3. siga incrementalmente até 0.5.0;
4. faça uma pausa e confirme que AR1×AR1/SpATS/INLA estão operacionais;
5. valide 0.6.0 e 0.7.0;
6. valide o ambiente Bayes antes de 0.8.0;
7. valide FieldSimR/FielDHub antes de 0.9.0;
8. somente então execute a bateria completa da 1.0.0;
9. congele o SHA-256 do **tarball formal R** da 1.0.0 separadamente do SHA do source snapshot;
10. preserve o diretório de evidências integralmente.

Esse fluxo permite demonstrar não apenas que a 1.0.0 funciona, mas que cada camada científica foi introduzida e validada de forma incremental.

---

## 48. Referências oficiais de ambiente Windows

- CRAN, R para Windows: `https://cran.r-project.org/bin/windows/base/`
- CRAN, Rtools: `https://cran.r-project.org/bin/windows/Rtools/`
- R-INLA: `https://www.r-inla.org/`
- CRAN package checks/manuals: `https://cran.r-project.org/`

---

**Conclusão:** a validação deve terminar não no source snapshot recebido, mas no `agriFieldSpatial_1.0.0.tar.gz` produzido localmente por `R CMD build`, checado com `R CMD check --as-cran`, instalado em biblioteca limpa e acompanhado de logs, `sessionInfo()` e SHA-256 próprios.
