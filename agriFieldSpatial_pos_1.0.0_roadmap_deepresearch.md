# agriFieldSpatial: roadmap científico recomendado após a versão 1.0.0

**Documento de planejamento pós-validação local**  
**Baseline:** `agriFieldSpatial 1.0.0 Consolidated Scientific Release`  
**Plataforma prioritária:** R, com Python apenas como backend opcional  
**Data da revisão:** 2026-09-02  
**Escopo:** recomendações para evolução científica e de engenharia após a validação local completa da versão 1.0.0

---

## 1. Síntese executiva

Após a validação local da `1.0.0`, o `agriFieldSpatial` já cobre de forma integrada os principais componentes de análise espacial de experimentos de campo: semântica do delineamento, baseline clássico e misto, variografia, anisotropia, kriging, estruturas row-column, AR1 × AR1, P-splines, modelos geoestatísticos, SPDE, inferência genética, influência, bootstrap espacial, camada Bayesiana, simulação, poder e recomendação de delineamentos.

A próxima fase não deve repetir funcionalidades que já existem. O maior ganho científico será obtido ao ampliar o pacote em cinco direções:

1. **não estacionariedade e efeitos espacialmente variáveis**;
2. **tempo, ambientes e G × E**, mantendo a estrutura espacial dentro de cada ensaio;
3. **genética quantitativa, genômica e enviromics**, conectadas aos ajustes espaciais;
4. **fenotipagem de alta resolução e covariáveis multiescalares**, sem transformar o pacote em processador de imagens;
5. **escalabilidade e experimentação on-farm/adaptativa**, com incerteza e decisão explícitas.

A sequência recomendada é:

| Versão | Tema principal | Prioridade | Complexidade |
|---|---|---:|---:|
| **1.1.0** | Não estacionariedade e coeficientes espacialmente variáveis | Muito alta | Alta |
| **1.2.0** | Ensaios espaço-temporais e medidas repetidas no campo | Muito alta | Alta |
| **1.3.0** | MET espacial, G × E e modelos fator-analíticos | Muito alta | Muito alta |
| **1.4.0** | Genômica espacial, parentesco e predição genética | Alta | Muito alta |
| **1.5.0** | Enviromics e reaction norms espacialmente informados | Alta | Muito alta |
| **1.6.0** | Fenotipagem UAV/HTP e covariáveis multiescalares | Alta | Alta |
| **1.7.0** | Modelos espaciais multi-trait e multivariados | Alta | Muito alta |
| **1.8.0** | Escalabilidade: TMB, NNGP, sparse GP e GPU opcional | Alta | Muito alta |
| **1.9.0** | On-farm experimentation, efeitos locais e desenho adaptativo | Muito alta | Muito alta |
| **2.0.0** | Consolidated Next-Generation Scientific Release | Muito alta | Muito alta |

A recomendação é **não desenvolver todas essas camadas simultaneamente**. Cada versão deve permanecer congelável, auditável e passível de validação numérica independente, como ocorreu na série `0.1.0 -> 1.0.0`.

---

# 2. O que o deep research indica sobre o ecossistema atual

## 2.1 O pacote já ocupa o espaço correto

`SpATS` continua sendo uma referência direta para análise de ensaios de campo por P-splines 2D. `sommer` combina modelos mistos, estruturas de covariância conhecidas, modelos multivariados, G × E e genética quantitativa. `statgenGxE` oferece análise de dados multiambiente e diferentes decomposições de G × E. `INLA` permanece uma plataforma extensa para modelos espaciais e espaço-temporais via SPDE. `sdmTMB` consolidou uma interface TMB para GLMMs espaciais e espaço-temporais com random fields, coeficientes espacialmente variáveis, efeitos temporais e famílias não gaussianas.

Portanto, a estratégia correta para o `agriFieldSpatial` é continuar como **framework agronômico design-aware e backend-aware**, e não tentar reimplementar todos esses motores.

## 2.2 Não estacionariedade é uma lacuna científica clara

A versão 1.0.0 já trata anisotropia e diferentes famílias de variograma, mas ainda parte predominantemente de uma estrutura espacial global para um ensaio.

A documentação atual do INLA permite SPDE Matérn não estacionário, com `tau(u)` e `kappa(u)` variando no espaço. O pacote `convoSPAT` implementa covariance functions não estacionárias por convolução, permitindo variação espacial de anisotropia, nugget e process variance.

Isto justifica tornar a não estacionariedade a primeira extensão pós-1.0.0.

## 2.3 Espaço-tempo deixou de ser uma extensão periférica

`sdmTMB` implementa campos espaço-temporais iid, AR1 ou random walk, coeficientes temporais e spatially varying coefficients. O INLA oferece replicações de SPDE e modelos de interação espaço-tempo. Ensaios com avaliações repetidas de vigor, altura, NDVI, biomassa, incidência de doença e outros fenótipos já não podem ser tratados satisfatoriamente apenas como uma sequência de mapas independentes.

## 2.4 MET, G × E e enviromics devem entrar depois do spatial single-trial

`statgenGxE` mostra que MET envolve estruturas próprias de ambiente, ano, local e suas interações. A própria documentação alerta que o uso de dados plot-level sem representar adequadamente o delineamento de cada ensaio pode ser inadequado. Esse ponto é exatamente onde `agriFieldSpatial` pode acrescentar valor: **ajustar cada trial espacialmente e propagar a incerteza para a camada MET**.

`sommer` fornece modelos multivariados, G × E, matrizes de parentesco/genômicas e splines espaciais. `EnvRtype` e seu sucessor em desenvolvimento, `envirotypeR`, mostram a evolução do ecossistema para enviromics e reaction norms.

## 2.5 Escalabilidade precisa ser planejada, não improvisada

`spNNGP` já oferece nearest-neighbor Gaussian processes. `GPyTorch` usa álgebra linear escalável, SKI/KISS-GP, métodos variacionais e GPU. `GSTools` fornece amplo catálogo geoestatístico e modelagem espaço-temporal em Python. `sdmTMB` usa TMB, GMRF e SPDE para escalar GLMMs espaciais.

Assim, uma futura camada de desempenho deve expor uma **API única**, mas nunca tornar Python ou GPU obrigatórios.

## 2.6 On-farm experimentation é a extensão aplicada mais promissora

Estudos recentes enfatizam que experimentos on-farm precisam considerar explicitamente desenho, distribuição espacial das observações e autocorrelação para alimentar decisões baseadas em dados. Outros trabalhos propõem efeitos de tratamento espacialmente variáveis e desenho experimental otimizado para objetivos agronômicos, como dose econômica ótima de nitrogênio.

Isto sugere que a `1.9.0` pode transformar o pacote de ferramenta para análise de ensaios em uma plataforma para **experimentação espacial iterativa e decisão local**.

---

# 3. Versão 1.1.0: Nonstationary Spatial Field Models

## 3.1 Objetivo

Permitir que a própria estrutura espacial varie dentro do campo, em vez de assumir um único range, sill, nugget ou anisotropia global.

## 3.2 Justificativa científica

Em campos extensos ou heterogêneos, a escala espacial pode mudar entre zonas de solo, declividade, textura, compactação, drenagem ou histórico de manejo.

Um variograma global pode representar apenas uma média de processos diferentes.

O INLA suporta SPDE não estacionário com parâmetros espaciais de escala e variância. `convoSPAT` permite modelos em que anisotropia, nugget e process variance variam no espaço.

## 3.3 Funções recomendadas

```r
afs_nonstationary_scan()
afs_local_variogram()
afs_local_anisotropy()
afs_fit_nonstationary()
afs_nonstationary_spde()
afs_nonstationary_compare()
afs_nonstationary_map()
```

## 3.4 Modelos

Incluir:

- moving-window/local variogram;
- local likelihood;
- spatially varying range;
- spatially varying process variance;
- spatially varying nugget;
- local anisotropy;
- SPDE não estacionário;
- stationary versus nonstationary comparison.

## 3.5 Backends

**Tier 1**

- motor R interno para diagnóstico local;
- INLA para SPDE não estacionário.

**Tier 2**

- `convoSPAT`.

## 3.6 Salvaguardas

Não permitir:

- janelas locais com número insuficiente de pares;
- mapas de range ou anisotropia sem medida de incerteza;
- seleção de modelo não estacionário apenas pela melhora de likelihood;
- superfícies hiperflexíveis sem penalização.

## 3.7 Validação

Simular:

- campo estacionário;
- dois ranges espaciais;
- gradiente de process variance;
- anisotropia que muda de direção;
- zona com nugget elevado;
- campo com fronteira abrupta.

A versão deve demonstrar que **não seleciona não estacionariedade sistematicamente quando a verdade é estacionária**.

---

# 4. Versão 1.2.0: Spatiotemporal Field Trials

## 4.1 Objetivo

Modelar conjuntamente espaço e tempo em experimentos com avaliações repetidas.

## 4.2 Aplicações agronômicas

- altura de plantas;
- cobertura do dossel;
- NDVI/NDRE;
- biomassa;
- umidade do solo;
- doença;
- infestação de insetos;
- fenologia;
- respostas após irrigação/fertilização.

## 4.3 Funções propostas

```r
afs_st_data()
afs_st_validate()
afs_st_variogram()
afs_st_fit()
afs_st_ar1()
afs_st_spde()
afs_st_predict()
afs_st_compare()
afs_st_anomaly()
afs_st_forecast()
```

## 4.4 Estruturas

Comparar:

- spatial + independent time;
- spatial + AR1 time;
- spatial + random walk time;
- separable covariance;
- nonseparable covariance quando disponível;
- independent spatial field by time;
- shared spatial field + temporal deviations;
- spatially varying temporal slope.

## 4.5 Backends

- `sdmTMB`;
- INLA;
- `glmmTMB`, quando a estrutura for equivalente e validada;
- GSTools, opcionalmente, para simulação/referência.

`sdmTMB` já disponibiliza campos espaço-temporais iid, AR1 e random walk, além de spatially varying coefficients.

## 4.6 Saídas importantes

Não limitar o resultado a superfícies por data.

Fornecer:

- persistence map;
- temporal decorrelation;
- spatial range through time;
- treatment × time × space patterns;
- prediction uncertainty;
- anomaly persistence;
- forecastability.

---

# 5. Versão 1.3.0: Spatial Multi-Environment Trials and G × E

## 5.1 Objetivo

Ligar análises espaciais single-trial à análise multiambiente sem perder a incerteza de primeiro estágio.

## 5.2 Por que esta versão deve vir antes da genômica

O primeiro problema é estrutural:

1. cada ensaio possui delineamento próprio;
2. cada ensaio possui heterogeneidade espacial própria;
3. BLUE/BLUP ajustados possuem PEV/SED;
4. somente depois esses resultados devem alimentar MET/G × E.

## 5.3 Funções propostas

```r
afs_met_data()
afs_met_stage1()
afs_met_weights()
afs_met_fit()
afs_met_gxe()
afs_met_fa()
afs_met_stability()
afs_met_adaptation()
afs_met_compare()
afs_met_predict()
```

## 5.4 Modelos

- two-stage MET com pesos;
- one-stage MET;
- genotype × environment;
- heterogeneous genetic variance;
- unstructured G × E;
- factor analytic FA1, FA2, ...;
- random regression across environmental gradients;
- genotype adaptability/stability;
- mega-environment support.

## 5.5 Backends

- `sommer`;
- `statgenGxE`;
- ASReml-R somente como backend opcional/proprietário;
- eventualmente TMB para modelos especialistas.

`statgenGxE 1.0.11` continua ativo e oferece estruturas envolvendo trial, year, location, region e nested scenarios. Sua própria documentação ressalta que plot data não devem ser tratados como se todos os trials fossem completamente casualizados.

## 5.6 Diferencial do agriFieldSpatial

O diferencial não será duplicar AMMI/GGE.

Será:

> **spatially corrected trial analysis + uncertainty propagation + G × E modeling.**

---

# 6. Versão 1.4.0: Spatial Genomics and Quantitative Genetics

## 6.1 Objetivo

Integrar correção espacial, matrizes genéticas e predição genômica.

## 6.2 Funções propostas

```r
afs_relationship()
afs_genomic_kernel()
afs_spatial_gblup()
afs_spatial_genomic()
afs_gxe_genomic()
afs_genomic_reliability()
afs_genomic_cv()
afs_genomic_selection_gain()
```

## 6.3 Estruturas genéticas

- pedigree matrix;
- additive genomic relationship;
- dominance;
- epistasis;
- hybrid relationship structures;
- single-step, quando backend suportar;
- genotype × spatial zone sensitivity.

## 6.4 Backends

- `sommer`;
- `BGLR`;
- `BGGE`;
- eventualmente `brms`/Stan ou PyMC para casos especialistas.

`sommer` oferece matrizes aditivas, dominância, epistasia, GWAS, modelos multivariados, G × E e modelagem espacial. `BGGE` oferece modelos Bayesianos de seleção genômica em G × E.

## 6.5 Pergunta científica central

A função não deve apenas comparar accuracy de genomic prediction.

Ela deve responder:

> Quanto da acurácia e da confiabilidade genética melhora quando a heterogeneidade espacial do trial é modelada corretamente?

## 6.6 Validação

Criar simulações cruzando:

- baixa/alta herdabilidade;
- baixa/alta estrutura espacial;
- diferentes números de marcadores;
- parentesco fraco/forte;
- G × E fraco/forte;
- genótipos relacionados versus não relacionados.

---

# 7. Versão 1.5.0: Enviromics and Reaction Norms

## 7.1 Objetivo

Conectar clima, solo, manejo e outros descritores ambientais à adaptação genética.

## 7.2 Motivo

A análise MET tradicional usa ambiente como fator.

A próxima etapa é decompor ambiente em covariáveis interpretáveis:

- precipitação;
- temperatura;
- radiação;
- déficit hídrico;
- solo;
- relevo;
- manejo;
- fenologia;
- indicadores derivados.

## 7.3 Funções propostas

```r
afs_env_data()
afs_env_align()
afs_env_features()
afs_env_kernel()
afs_reaction_norm()
afs_gxe_env()
afs_env_importance()
afs_env_cluster()
afs_env_predict()
```

## 7.4 Interoperabilidade

Evitar duplicar coleta climática.

Adapters possíveis:

- `envirotypeR`;
- `EnvRtype`;
- `agriClimateRisk`;
- `agriLandSuit`;
- raster/`terra`.

`EnvRtype` já trabalha com environmental kinships e reaction-norm genomic prediction, enquanto o desenvolvimento migra para `envirotypeR`.

## 7.5 Diferencial

A contribuição específica deve ser:

> **combinar environmental similarity com a estrutura espacial interna dos ensaios e com a incerteza dos estimadores genéticos.**

---

# 8. Versão 1.6.0: High-Throughput Phenotyping and Multiscale Spatial Covariates

## 8.1 Objetivo

Integrar covariáveis derivadas de UAV, sensores e rasters às parcelas experimentais.

## 8.2 Limite de escopo

O pacote **não deve virar um processador de imagens brutas**.

A função deve começar preferencialmente em produtos já ortorretificados ou indicadores plot-level.

## 8.3 Funções propostas

```r
afs_raster_align()
afs_plot_extract()
afs_covariate_stack()
afs_multiscale_covariates()
afs_spatial_drift_covariates()
afs_htp_longitudinal()
afs_htp_adjust()
afs_sensor_fusion()
```

## 8.4 Fontes

- RGB;
- multispectral;
- thermal;
- DSM/CHM;
- soil EC;
- yield monitor;
- soil moisture;
- topography;
- satellite.

`terra` atualmente suporta grandes rasters, operações espaciais e predição/interpolação. Ferramentas emergentes como `uavRpheno` já extraem canopy cover, canopy volume, NDVI e outros indicadores em ensaios.

## 8.5 Modelagem

Separar três papéis de uma covariável HTP:

1. **confounder/control covariate**;
2. **intermediate phenotype**;
3. **prediction feature**.

O pacote deve impedir que uma variável pós-tratamento seja usada automaticamente como covariável de ajuste causal.

---

# 9. Versão 1.7.0: Multivariate and Multi-Trait Spatial Models

## 9.1 Objetivo

Modelar múltiplos fenótipos conjuntamente, preservando correlação genética, residual e espacial.

## 9.2 Aplicações

- rendimento + altura;
- rendimento + maturidade;
- produtividade + severidade de doença;
- biomassa + NDVI;
- múltiplos nutrientes;
- componentes de produção.

## 9.3 Funções propostas

```r
afs_multitrait_data()
afs_multitrait_fit()
afs_multitrait_spatial()
afs_multitrait_gxe()
afs_multitrait_blup()
afs_genetic_correlation()
afs_spatial_correlation()
afs_selection_index()
```

## 9.4 Backends

- `sommer`;
- tinyVAST/TMB para aplicações multivariadas;
- INLA em submodelos adequados;
- MCMC opcional.

O `sommer` já é explicitamente um solver de modelos lineares mistos uni e multivariados com estruturas de covariância conhecidas e desconhecidas. `sdmTMB` recomenda tinyVAST para aplicações multivariadas e structural equation models espaciais/dinâmicos.

## 9.5 Validação

Não basta recuperar médias.

Testar:

- variâncias;
- covariâncias;
- correlações;
- BLUP multivariado;
- borrowing of information;
- cobertura;
- resposta indireta à seleção.

---

# 10. Versão 1.8.0: Scalable Spatial Computing

## 10.1 Objetivo

Permitir que a mesma API opere em:

- dezenas de parcelas;
- centenas;
- milhares;
- grandes on-farm strip trials;
- HTP com muitos pontos;
- grandes coleções MET.

## 10.2 Funções propostas

```r
afs_scale_plan()
afs_sparse_fit()
afs_nngp()
afs_tmb_spatial()
afs_gpu_gp()
afs_benchmark()
afs_memory_plan()
afs_chunk_predict()
```

## 10.3 Backends

### R

- TMB / `sdmTMB`;
- `spNNGP`;
- INLA;
- Matrix sparse.

### Python opcional

- GPyTorch;
- GSTools.

`spNNGP` representa uma rota NNGP para grandes dados. GPyTorch oferece SKI/KISS-GP, métodos variacionais e aceleração GPU. GSTools oferece geração de campos, variografia, kriging e modelagem espaço-temporal em Python.

## 10.4 Regra de design

A API não deve exigir que o usuário saiba qual backend usar.

Criar:

```r
afs_scale_plan(
    n,
    geometry,
    family,
    model,
    memory,
    gpu = "auto"
)
```

O resultado deve explicar:

- backend escolhido;
- motivo;
- aproximação usada;
- perda esperada;
- memória estimada;
- capacidade de predição;
- validation tier.

## 10.5 Benchmark formal

Esta versão deve inaugurar um benchmark congelado com:

- tempo;
- memória;
- erro numérico;
- diferenças de estimativas;
- escalabilidade;
- CPU versus GPU;
- small exact model versus scalable approximation.

---

# 11. Versão 1.9.0: On-Farm Experimentation and Adaptive Spatial Design

## 11.1 Objetivo

Estender o pacote de field trials clássicos para experimentação em escala de fazenda e ciclos sequenciais de decisão.

## 11.2 Justificativa

Trabalhos recentes mostram que a utilidade de dados on-farm para modelos preditivos depende fortemente do delineamento e da distribuição espacial das observações.

Há também propostas Bayesianas para efeitos de tratamento espacialmente correlacionados e trabalhos recentes de otimização Bayesiana do delineamento para estimar dose econômica ótima de N.

## 11.3 Funções propostas

```r
afs_ofe_data()
afs_local_treatment_effect()
afs_spatial_response_surface()
afs_management_zone_effect()
afs_counterfactual_map()
afs_sequential_design()
afs_active_design()
afs_expected_information_gain()
afs_economic_optimum()
afs_next_trial()
```

## 11.4 Efeitos de tratamento espacialmente variáveis

Permitir modelos do tipo:

\[
Y(s) =
\mu(s)
+
\tau(s)T
+
\varepsilon(s),
\]

em que \(\tau(s)\) representa efeito local do tratamento.

Isto é diferente de apenas interpolar produtividade.

## 11.5 Desenho adaptativo

A próxima recomendação de parcelas deve considerar:

- incerteza atual;
- custo;
- restrições de maquinário;
- tamanho mínimo da faixa;
- efeito esperado;
- variabilidade espacial;
- informação esperada;
- exploração versus confirmação.

## 11.6 Decisão agronômica

A saída pode oferecer:

- economic optimum;
- risk-adjusted optimum;
- spatially varying optimum;
- probability of benefit;
- expected regret;
- value of additional experimentation.

## 11.7 Salvaguarda central

Evitar linguagem causal quando o delineamento não permite identificar causalmente o efeito.

Criar um `causal_identification_status` explícito:

- randomized;
- randomized_with_interference_risk;
- quasi-randomized;
- observational;
- unsupported.

---

# 12. Versão 2.0.0: Consolidated Next-Generation Scientific Release

## 12.1 Objetivo

Consolidar a série pós-1.0.0 em uma nova API estável.

Nenhum novo módulo científico deve ser adicionado depois do feature freeze.

## 12.2 Conteúdo

A 2.0.0 deve consolidar:

1. stationary + nonstationary spatial models;
2. spatiotemporal field trials;
3. spatial MET/G × E;
4. genomic spatial prediction;
5. enviromics/reaction norms;
6. HTP/multiscale covariates;
7. multivariate spatial models;
8. scalable backends;
9. on-farm/adaptive experimentation.

## 12.3 Novos datasets congelados

Recomenda-se ampliar o conjunto de fixtures para pelo menos 20:

- nonstationary truth;
- space-time AR1;
- space-time random walk;
- MET FA2 truth;
- genomic GBLUP truth;
- reaction norm truth;
- multispectral covariates;
- correlated multi-trait;
- NNGP scalability;
- spatially varying treatment effect.

## 12.4 Validation matrix 2.0

Cada função deve possuir:

- API signature;
- design domain;
- response domain;
- backend;
- validation tier;
- numerical invariant;
- differential reference;
- metamorphic test;
- property test;
- benchmark;
- failure mode;
- migration note.

## 12.5 Artigo científico

A 2.0.0 deve ser acompanhada por um estudo de software/metodologia com quatro blocos:

### A. Simulation benchmark

Comparar:

- clássico;
- mixed;
- AR1×AR1;
- SpATS;
- stationary GP;
- nonstationary GP;
- space-time;
- scalable approximation.

### B. Genetic benchmark

Avaliar:

- genotype recovery;
- PEV;
- SED;
- reliability;
- heritability;
- rank stability;
- genomic prediction accuracy.

### C. Real applications

Recomenda-se pelo menos:

- breeding field trial;
- longitudinal HTP trial;
- multi-environment trial;
- on-farm strip trial.

### D. Decision study

Mostrar como o modelo espacial altera a recomendação de delineamento ou manejo futuro.

---

# 13. Priorização prática

## 13.1 Sequência recomendada

### Fase A: ampliar o modelo espacial

**1.1.0 Nonstationarity**  
**1.2.0 Space-time**

Essas duas versões ampliam diretamente o núcleo atual do pacote.

### Fase B: conectar melhoramento

**1.3.0 MET/G × E**  
**1.4.0 Genomics**  
**1.5.0 Enviromics**

Esta fase torna o pacote particularmente forte para melhoramento vegetal.

### Fase C: ampliar fontes de informação

**1.6.0 HTP/remote sensing**  
**1.7.0 Multi-trait**

### Fase D: escala e decisão

**1.8.0 Scalable computing**  
**1.9.0 On-farm/adaptive experiments**

### Fase E

**2.0.0 Consolidated Next-Generation Scientific Release**

---

# 14. Funções que não recomendo adicionar imediatamente

## 14.1 Mais funções básicas de kriging

A versão 1.0.0 já cobre o núcleo necessário.

Adicionar dezenas de wrappers para kriging pouco acrescentaria cientificamente.

## 14.2 Deep learning genérico

Não incluir CNN, transformers ou redes neurais apenas por tendência.

Deep learning deve entrar somente quando houver um problema bem definido, como:

- imagem plot-level;
- spatiotemporal HTP;
- scalable GP/deep kernel learning.

## 14.3 Python obrigatório

Python deve permanecer opcional.

A instalação base do pacote precisa continuar funcionando em R.

## 14.4 Duplicação de statgenGxE, sommer ou EnvRtype

O pacote deve orquestrar esses ecossistemas quando apropriado, adicionando:

- design awareness;
- spatial correction;
- uncertainty propagation;
- common outputs;
- audit trail.

## 14.5 Seleção automática irrestrita

Mesmo na 2.0.0, `auto` deve significar **roteamento auditável entre candidatos validados**, e não procurar livremente centenas de modelos até encontrar o melhor score.

---

# 15. Novas classes recomendadas

A expansão pós-1.0.0 justificaria poucas novas classes S7.

## 15.1 AfsSpatiotemporalSpec

```text
space
time
spatial_structure
temporal_structure
interaction
family
prediction_horizon
```

## 15.2 AfsMETSpec

```text
trial
location
year
environment
stage1
stage2
weights
gxe_structure
factor_rank
```

## 15.3 AfsGenomicSpec

```text
relationship_matrix
kernel
genetic_effect
gxe_kernel
validation_scheme
```

## 15.4 AfsScaleSpec

```text
n
memory_limit
backend
approximation
gpu
tolerance
```

## 15.5 AfsAdaptiveDesignSpec

```text
objective
budget
constraints
utility
risk
candidate_locations
interference
```

Não recomendo converter os grandes resultados dessas análises para S7. Os resultados podem continuar S3.

---

# 16. Backends recomendados por área

| Área | Backends prioritários |
|---|---|
| Nonstationary | INLA, convoSPAT |
| Space-time | sdmTMB, INLA |
| MET/G × E | sommer, statgenGxE |
| Genomics | sommer, BGLR, BGGE |
| Enviromics | envirotypeR/EnvRtype |
| HTP/raster | terra, sf |
| Multi-trait | sommer, tinyVAST/TMB |
| Large spatial | spNNGP, TMB, INLA |
| Python geostatistics | GSTools |
| GPU GP | GPyTorch |
| On-farm | native + INLA/TMB + optimization layer |

---

# 17. Política de validation tier pós-1.0.0

## Tier 1

Pode entrar no workflow automático:

- stationary single-trial methods já validados;
- nonstationary methods após benchmark completo;
- space-time Gaussian models bem validados;
- two-stage MET com propagação de PEV/SED.

## Tier 2

Disponível com aviso científico:

- SPDE nonstationary;
- complex FA;
- multivariate spatial;
- genomic G × E;
- spatially varying coefficient models;
- MCMC specialist.

## Tier 3

Explicitamente expert:

- GPU GP;
- deep kernel;
- custom TMB;
- custom PyMC;
- bespoke nonseparable covariance;
- causal/spillover models ainda experimentais.

---

# 18. Roadmap resumido

```text
agriFieldSpatial 1.0.0
    |
    +-- 1.1.0  Nonstationary spatial models
    |
    +-- 1.2.0  Spatiotemporal field trials
    |
    +-- 1.3.0  Spatial MET + GxE + FA
    |
    +-- 1.4.0  Spatial genomics
    |
    +-- 1.5.0  Enviromics + reaction norms
    |
    +-- 1.6.0  UAV/HTP + multiscale covariates
    |
    +-- 1.7.0  Multi-trait spatial models
    |
    +-- 1.8.0  Scalable GP/TMB/NNGP/GPU
    |
    +-- 1.9.0  On-farm + adaptive experiments
    |
    +-- 2.0.0  Consolidated Next-Generation Scientific Release
```

---

# 19. Minha recomendação de início

Após a validação local completa da 1.0.0, a **versão 1.1.0 deve ser a próxima versão implementada**.

Ela possui o melhor equilíbrio entre:

- continuidade com o núcleo atual;
- inovação científica;
- diferenciação em relação aos pacotes existentes;
- possibilidade de simulação com verdade conhecida;
- impacto imediato em ensaios agronômicos reais.

A ordem recomendada é, portanto:

> **1.1.0 Nonstationary Spatial Models -> 1.2.0 Spatiotemporal Field Trials -> 1.3.0 Spatial MET/G × E.**

Somente depois desses três pilares eu avançaria para genômica, enviromics e HTP.

---

# 20. Referências e recursos consultados no deep research

## Ecossistema R

1. **SpATS**. Spatial analysis of field trials with two-dimensional P-splines.  
   CRAN/GitHub documentation: https://github.com/cran/SpATS

2. **sommer 4.4.6**. Mixed-model solver with multivariate models, known covariance matrices, quantitative genetics, G × E and two-dimensional splines.  
   https://CRAN.R-project.org/package=sommer

3. **statgenGxE 1.0.11**. Genotype by environment analysis for multi-environment plant-breeding trials.  
   https://CRAN.R-project.org/package=statgenGxE

4. **sdmTMB**. Spatial and spatiotemporal GLMMs using TMB and SPDE/GMRF structures.  
   https://github.com/sdmtmb/sdmtmb

5. **INLA**. SPDE Matérn, nonstationary SPDE, replicated spatial fields and space-time models.  
   https://www.r-inla.org/

6. **convoSPAT 1.2.7**. Convolution-based nonstationary Gaussian-process modeling.  
   Risser, M. D. & Calder, C. A. (2017). *Journal of Statistical Software*, 81(14).  
   DOI: https://doi.org/10.18637/jss.v081.i14

7. **terra 1.9-46**. Large raster/vector spatial-data processing and prediction.  
   https://CRAN.R-project.org/package=terra

8. **BGGE 0.6.5**. Bayesian genomic linear models for genotype × environment genomic selection.  
   https://CRAN.R-project.org/package=BGGE

## Python

9. **GSTools**. Random fields, variogram fitting, kriging and space-time geostatistics.  
   Müller, S., Schüler, L., Zech, A. & Heße, F. (2022). *Geoscientific Model Development*, 15, 3161–3182.  
   DOI: https://doi.org/10.5194/gmd-15-3161-2022

10. **GPyTorch**. Scalable Gaussian-process inference with GPU support, SKI/KISS-GP and variational methods.  
    https://github.com/cornellius-gp/gpytorch

## Experimentação on-farm e decisão

11. Colaço, A. F., Bramley, R. G. V., Richetti, J. et al. (2025). What makes on-farm experimental data suitable for data-driven decision-making? Implications of trial design and spatial distribution of field data for machine learning models. *Precision Agriculture*, 26, 85.  
    DOI: https://doi.org/10.1007/s11119-025-10280-y

12. Bayesian inference of spatially correlated random parameters for on-farm experiment. *Field Crops Research* 281 (2022), 108477.  
    DOI: https://doi.org/10.1016/j.fcr.2022.108477

13. Meyer-Aurich, A. et al. (2025). Bayesian-optimized experimental designs for estimating the economic optimum nitrogen rate: a model-averaging approach. *Agronomy Journal*.  
    DOI: https://doi.org/10.1002/agj2.70087

## HTP

14. High-throughput UAV phenotyping for plot-level harvest index estimation in wheat fields. *Current Plant Biology* 45 (2026), 100582.  
    DOI: https://doi.org/10.1016/j.cpb.2026.100582

---

# 21. Conclusão

O caminho pós-1.0.0 mais coerente não é aumentar o número de métodos semelhantes. É transformar o `agriFieldSpatial` em uma plataforma que mantenha o mesmo princípio científico da primeira série de releases:

> **delineamento primeiro, processo espacial depois, inferência com incerteza e decisão somente quando sustentada pelo desenho experimental.**

A versão 1.1.0 deve, portanto, iniciar pela **não estacionariedade**, seguida de **espaço-tempo** e **MET espacial**. Essa sequência amplia o núcleo científico do pacote antes de incorporar novas fontes de informação, como marcadores genômicos, enviromics e fenotipagem remota. A escalabilidade e a experimentação adaptativa devem vir por último, quando todos os estimandos que serão acelerados ou utilizados para decisão já estiverem cientificamente consolidados.
