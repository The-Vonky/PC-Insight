# BENCH-02 — Protocolo experimental de resultados

Baseline a769c9f atualizado pelo operador. Núcleo scalar importado, ainda não compilado. Rust e PowerShell ausentes no ambiente do assistente. Não acionar CI nem instalar toolchain na estação corporativa nesta etapa.

## Contrato
Cada série tem exatamente três resultados completos, índices 1..3 sem duplicação, mesmo MetricId, MethodId e unidade, valores finitos e positivos. Não preencher amostras ausentes ou canceladas com zero. Métricas iniciais: CPU scalar single (lane-steps/s), latência RAM (ns), leitura/escrita/cópia RAM (bytes/s). Cada execução futura deverá registrar método fixado, versão/build, variante, threads, afinidade, tamanho de working set, perfil de energia, temperaturas e condições de execução. O MethodId experimental NÃO autentica essas condições. Comparabilidade e qualidade física ainda não avaliadas. Contrato atual apenas verifica campos mínimos e resume mínimo/mediana/máximo/dispersão (max-min)/mediana. Nenhuma pontuação, referência, recomendação de compra ou resultado medido fabricado. As fixtures sintéticas são exclusivamente testes de contrato. EvidenceTrust=NotVerified sempre.

## Integração futura
Separar saúde, desempenho e adequação ao perfil. Score relativo só com referências reais versionadas, mesma configuração metodológica e evidência completa; scores entre ferramentas distintas não comparáveis. Não converter benchmarks de velocidade em certificado de integridade. RAM exige orçamento explícito baseado na memória disponível e não em fallback inventado. GPU e disco terão contratos próprios. Execução de benchmark permanece bloqueada até aprovação de ambiente, sensores reais, guard independente, limites, consentimento, preflight e cancelamento. Nenhum executor de carga incluído. Não repetir simulações já aprovadas apenas por esta alteração.

Teste puro: `.\spikes\bench-02\Test-ResultRules.ps1` (12 casos, não executados pelo assistente). Nenhuma dependência adicional. PC-01 segue aberto; não é aprovação de PC-02.
