# PC Insight

Plataforma de diagnóstico de computadores, saúde observável de hardware, benchmarks, estabilidade e recomendações de upgrades contextualizadas.

## Estado atual

- PC-00: discovery documental inicial concluído.
- PC-01: auditoria parcial, em andamento; PC-02 a PC-08 ainda sem aprovação formal.
- Protótipo Windows validado em uma estação: inventário, telemetria passiva, revisão de armazenamento e interface offline. 86 casos em regressão completa + 12 casos de contrato de benchmark + 15 verificações de avaliação (113 acumulados, em execuções distintas).
- CPUID isolado validado; SMART ATA parcial; AMD ADL coletado experimentalmente. Núcleos CPU/RAM importados seletivamente, testes Rust pendentes. Nenhum motor de benchmark ativo aprovado.
- Launcher experimental desktop: `prototype/desktop-01/Start-PCInsight.cmd` (usuário comum, máquina autorizada). Gera novo relatório passivo; SMART avançado, CPUID e ADL não executados por esse fluxo. Sem instalação, elevação ou testes de carga. Temperatura CPU indisponível na estação testada.
- Não é release comercial. Stress bloqueado; auditoria de terceiros, sensores reais, watchdog independente e validação multihardware pendentes.

## Núcleo C# (novo)

`src/PCInsight.{Core,Engines,Collectors.Windows,Cli}`. Motores de CPU/RAM/disco com verificação de erro e **gate de segurança** (ADR-002); roadmap em `docs/ROADMAP-DIAGNOSTICO-COMPLETO.md`. Checks: `dotnet run --project tests/PCInsight.Engines.Checks` (60) e `tests/PCInsight.Core.Checks`. CLI: `pcinsight scan` e `pcinsight test <cpu|ram|disk|all> --authorized --consent ENTENDO`. Coletores Windows e sensores ainda não validados em hardware real.

## Diretrizes

Windows 10/11 x64 inicialmente; local-first, offline, investimento inicial zero para prototipagem, máxima reutilização segura de open source. Produto independente; gestão corporativa em fase posterior. Saúde, desempenho e adequação são avaliações distintas. Ausência de dados não é ausência de defeitos. Não alterar configurações, desabilitar proteções ou executar stress sem consentimento e controles validados. Não coletar identificadores ou conteúdo desnecessários.

## Roadmap

| Missão | Entrega |
|---|---|
| PC-00 | Discovery documental |
| PC-01 | Auditoria de fontes, licenças, segurança e integração |
| PC-02 | ADR de seleção da fundação |
| PC-03 | Prova de conceito integrada offline |
| PC-04 | Validação reproduzível em hardware real |
| PC-05 | Motor de inteligência contextual |
| PC-06 | Interface desktop estilo Speedtest |
| PC-07 | Piloto corporativo autorizado |
| PC-08 | Gestão de parque tecnológico |

Licença do produto próprio ainda não definida. Nenhum componente de terceiros deve ser redistribuído sem revisão de suas obrigações.
