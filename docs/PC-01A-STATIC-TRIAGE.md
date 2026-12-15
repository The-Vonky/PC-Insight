# PC-01A — Triagem estática de candidatos
Data: 2026-12-15. Status: PARCIAL; PC-01 aberta. Não é pentest, aprovação de licença, nem validação de hardware.

## Revisões fixadas
- CPU ZeeZ: 1dd83816243d00e31e588fc68fbc3f66a6c998aa, 447 blobs, árvore não truncada, Rust 1.95 declarado, v1.1.0.
- SPECS: 1429a2eb164856b1f933f757a95f79055b294f6d, 69 blobs, árvore não truncada, .NET 8 Windows/WPF.
- PC Insight baseline: e8e07fc7eb55efa2fb8d4b1f34dda5c810b64842.
- StressLab: documentação consultada em https://stresslab.dev/ e https://sourceforge.net/projects/stresslab/files/; MIT declarado, revisão/hash do código ainda não fixados. Nenhum binário executado.

## Achados e decisões propostas
| ID | Candidato | Evidência | Consequência / ação |
|---|---|---|---|
| Z01 | CPU ZeeZ | [Cargo.toml](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/Cargo.toml#L16-L55) | Workspace core/platform; GUI opcional; experimentar build sem default features. Licença raiz MIT OR Apache-2.0, revisão transitiva pendente. |
| Z02 | CPU ZeeZ | [main.rs](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/src/main.rs#L166-L201) | JSON, sensores e alguns benchmarks via CLI; não há exposição CLI de todos os testes nessa lista. Adaptadores seletivos; evitar automação da GUI. |
| Z03 | CPU ZeeZ | [actions](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/crates/core/src/actions.rs#L1-L9), [executor](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/src/executor.rs) | Operações administrativas tipadas; não equivalem a autorização para nosso MVP. Excluir executor de mudanças, funções de manutenção e elevação automática. |
| Z04 | CPU ZeeZ | [update](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/src/update.rs#L301-L351) | Atualizador usa rede, curl e verificação de checksum; remover do núcleo offline, não assumir que checksum equivale a assinatura confiável. |
| Z05 | CPU ZeeZ | [Windows backend](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/crates/platform/src/hw/windows.rs#L1-L10), [documentação PawnIO](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/docs/windows-pawnio.md) | Driver, DLL e módulos externos; sem driver, funcionalidades privilegiadas degradam. Revisar proveniência, permissões, assinaturas, licenças e compatibilidade com EDR; não instalar no MVP inicial. |
| Z06 | CPU ZeeZ | [benchkit](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/src/benchkit.rs#L1-L90) | Métricas de referência próprias, repetição, mediana e dispersão; não comparáveis diretamente a outros benchmarks. Validar cobertura, valores finitos, erro e cancelamento. |
| Z07 | CPU ZeeZ | [drivetest](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/src/drivetest.rs), [diskbench](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/src/diskbench.rs) | Há self-test que exige admin e benchmark que escreve arquivo. Bloquear ambos até validação de preflight, limites, cancelamento e limpeza. |
| Z08 | CPU ZeeZ | [availability](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/crates/core/src/availability.rs), [health](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/crates/core/src/health.rs), [bottleneck](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/crates/core/src/bottleneck.rs) | Há modelagem de disponibilidade e regras de diagnóstico, parte orientada a jogos; adaptar e validar para uso empresarial, não adotar score diretamente. |
| Z09 | CPU ZeeZ | [CI](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/.github/workflows/ci.yml) | Workflow inclui testes, checagem de dependências e build sem GUI; existência de workflow não comprova execução bem-sucedida nesta revisão. |
| S01 | SPECS | [HealthAnalyzer](https://github.com/unupunct/SPECS/blob/1429a2eb164856b1f933f757a95f79055b294f6d/src/SPECS/Services/HealthAnalyzer.cs#L8-L85) | Saúde começa em 100; se atributos ausentes nenhuma penalidade e pode resultar Excellent. Rejeitar regra; estado desconhecido explícito. |
| S02 | SPECS | [ScoreService](https://github.com/unupunct/SPECS/blob/1429a2eb164856b1f933f757a95f79055b294f6d/src/SPECS/Services/ScoreService.cs#L60-L77) | WMI nulo assume 4 GB; recomendação universal de 16 GB sem carga real. Rejeitar defaults inventados. |
| S03 | SPECS | [ScoreService](https://github.com/unupunct/SPECS/blob/1429a2eb164856b1f933f757a95f79055b294f6d/src/SPECS/Services/ScoreService.cs#L119-L157) | GPU por padrões de nome, não benchmark medido. Rejeitar como métrica de desempenho. |
| S04 | SPECS | [ScoreService](https://github.com/unupunct/SPECS/blob/1429a2eb164856b1f933f757a95f79055b294f6d/src/SPECS/Services/ScoreService.cs#L8-L29) | Média simples, sem perfil contextual; não usar para adequação. |
| S05 | SPECS | [DiskBenchmarkService](https://github.com/unupunct/SPECS/blob/1429a2eb164856b1f933f757a95f79055b294f6d/src/SPECS/Services/DiskBenchmarkService.cs) | Diretório e arquivo fixos, criação/truncamento e limpeza; risco de colisão. Erro geral pode retornar resultado parcial sem contrato explícito suficiente. Não reutilizar sem correção. |
| S06 | SPECS | [HealthAnalyzer](https://github.com/unupunct/SPECS/blob/1429a2eb164856b1f933f757a95f79055b294f6d/src/SPECS/Services/HealthAnalyzer.cs#L88-L97) | Extrapolação linear de desgaste não é previsão confiável de falha. Não usar como vida útil prevista. |
| S07 | SPECS | [projeto](https://github.com/unupunct/SPECS/blob/1429a2eb164856b1f933f757a95f79055b294f6d/src/SPECS/SPECS.csproj#L31-L35), [SmartService](https://github.com/unupunct/SPECS/blob/1429a2eb164856b1f933f757a95f79055b294f6d/src/SPECS/Services/SmartService.cs), [SensorService](https://github.com/unupunct/SPECS/blob/1429a2eb164856b1f933f757a95f79055b294f6d/src/SPECS/Services/SensorService.cs) | Integra LHM 0.9.3, WMI, counters; possível referência para coletores. Licenças, vulnerabilidades, associação correta disco/atributo e hardware real pendentes. |

## Recomendação provisória
1. CPU ZeeZ: primeiro candidato ao spike de coleta headless, sem driver adicional, sem rede, sem alterações de sistema. Não aprovar fork integral. Preferir reutilizar crates/módulos com contratos claros.
2. SPECS: referência complementar de coletores Windows; descartar motor de score e saúde sem reimplementação/validação.
3. StressLab: complemento em investigação; fixar fonte e revisão, revisar dependências e protocolos antes de considerar execução. Não testar carga combinada em produção.

## Gates para PC-01B
- [ ] Inspeção completa das superfícies críticas, incluindo stress, temporários, subprocessos e coleta de identificadores.
- [ ] Inventário transitivo/SBOM, advisories, licenças dos componentes, drivers, ferramentas empacotadas e redistribuição.
- [ ] Build fixado, logs de teste e execução isolada em ambiente autorizado; não baixar/executar binários não verificados.
- [ ] Contrato de diagnóstico: observado, indisponível, não suportado, falhou, cancelado; cobertura separada de score.
- [ ] Comparação de inventário, SMART, sensores e medições com referências independentes em Windows real; repetir e registrar dispersão.
- [ ] PC-02 ADR apenas após evidências suficientes; aprovação de release comercial separada.

Nenhum código externo incorporado nesta etapa, nenhuma dependência aprovada, nenhum teste físico executado. A análise estática foi seletiva; não se atribui porcentagem de reutilização nem segurança global.
