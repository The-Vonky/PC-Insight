# ADR-001 — Fundação candidata do produto desktop

Data: 2026-12-15 | Estado: PROPOSTA CONDICIONAL, não aprovação formal PC-02.
Baseline: 50e169172d51dd8d9ba10b4467fa6b79ed56d05d. PC-01 parcial.

## Contexto
Produto independente, Windows x64 local-first, experiência de análise simples e relatório profundo. O launcher PowerShell/WinForms e HTML provaram o fluxo passivo em uma estação; 113 verificações acumuladas em execuções distintas. Não constituem validação comercial. CPUID nativo isolado foi validado; SMART ATA parcial, GPU AMD ADL experimental; CPU package indisponível. Núcleos Rust CPU/RAM são fixtures não compiladas. Stress bloqueado.

## Alternativas
| Opção | Benefício | Custo / risco | Decisão proposta |
|---|---|---|---|
| PowerShell + WinForms | Reaproveitamento imediato, nenhuma toolchain nova na estação | Empacotamento, UX, tipagem e manutenção limitados | Preservar como referência e ferramenta de validação, não produto final |
| C#/.NET + WPF | UI Windows nativa, integração Win32, proximidade com coletores existentes e P/Invoke já experimentado | Portabilidade futura limitada, SDK e distribuição precisam ser avaliados | Candidata principal ao núcleo/orquestrador e UI |
| Rust + Tauri/WebView | Reuso Rust e UI web | Mais toolchains, fronteira IPC, dependência WebView e integração Win32 | Reserva; não adotar por aparência |
| Fork integral upstream | Cobertura inicial | Superfícies de atualização, driver, mudanças do sistema, licenças e métricas incompatíveis | Rejeitado como caminho inicial; reutilização seletiva |

Não fixar versão .NET nem iniciar dependências até verificar suporte vigente, Windows alvo, licença e build reproduzível em ambiente aprovado. Não instalar SDK na estação corporativa sem autorização. C# coordena; Rust continua opcional para motores isolados, sem FFI privilegiada. Nenhuma conclusão de auditoria global.

## Fronteiras de módulos propostas
- Core: contratos versionados, estados explícitos, regras puras, perfil, proveniência. Sem UI nem processos.
- Windows.Collectors: sondas passivas separadas por fonte; timeout, privilégios mínimos, ausência explícita, identidade local de componente. Sem dados de usuário/serial/hostname desnecessários.
- Application: orquestra sessão, progresso, cancelamento, relatório e estado parcial; nenhum botão pode autorizar execução por conta própria.
- WorkerHost: executáveis fixados e verificados, argumentos tipados, árvore de processos, limites e guard independente. Não aceita comando arbitrário.
- Engines: CPUID, SMART, CPU/RAM/GPU/disco como adaptadores segregados; somente componentes auditados, sem instalação automática.
- Desktop: WPF candidata, UI sem acesso direto ao hardware, seleção de perfil, estado/progresso, resultados; não roda coletor no thread de interface.
- Report: JSON canônico versionado, HTML local com encoding e CSP; publicação de relatório completo apenas após validação; falha e parcial separados. Histórico local opt-in conforme retenção.

## Gate de carga
Modo passivo pode degradar por falta de sensor. Benchmarks e stress permanecem bloqueados. Pré-requisitos: autorização explícita do ambiente e usuário, sensores reais verificados e frescos, limites por componente, saúde e recursos livres, deadline e heartbeat independentes de UI/monitor, parada e confirmação da árvore, cancelamento, integridade de binário, limites de memória/I/O, testes em máquina autorizada. Sem raw disk write, alteração de energia, BIOS, EDR ou instalação de driver implícita.

## Sequência de migração
1. Congelar baseline e contratos; fixtures sanitizadas de inventário, SMART parcial, telemetria parcial, perfil e alertas. Migrar regras puras primeiro, paridade com baseline.
2. Validar build .NET sem dependências não aprovadas, toolchain fixada, testes em runner autorizado. SDK/runtime e assinatura/redistribuição avaliados antes de publicar. Não acionar CI automaticamente neste ADR.
3. Migrar orquestração e sondas Windows com o mínimo de reescrita; comparar relatórios e tempos. Preservar PowerShell como referência.
4. Criar UI WPF mínima com dados reais e estado assíncrono; não inventar notas ou fontes. Validar offline, usuário comum, coleta parcial, erro, repetição, cancelamento.
5. Integrar CPUID/SMART após verificação de distribuição; sensores privilegiados em laboratório autorizado; preparar motores CPU/RAM com testes de integridade. Só então autorizar benchmark por gate individual.
6. Pacote portátil de diagnóstico passivo antes de instalador comercial; distribuição, assinatura, SBOM, LGPD e suporte passam por gate próprio.

## Critérios de aceite do núcleo passivo
- Paridade semântica com resultados confirmados, sem regressão nas 113 verificações existentes (ou substituições documentadas).
- Falta de dados nunca vira zero, sucesso ou nota; nenhuma compra sem evidência e compatibilidade.
- Uma análise local sem Git/terminal/elevação no uso final; nenhum download no runtime.
- Testes de schema, regras, isolamento de UI, deadline, cancelamento e erros; auditoria de dependências e pacotes.
- Hardware representativo Intel/AMD, notebooks/desktops, SSD SATA/NVMe/HDD, GPU integrada/dedicada; dados comparados a fonte independente. Uma estação não basta.
- Nenhuma liberação de carga pela aprovação do núcleo passivo.

## Bloqueios e decisão
PC-01 continua aberta (licenças transitivas, build, drivers, auditoria). PC-02 não aprovada: proposta permite preparar contratos e prova de compilação, não aprovar release. Investimento inicial adicional identificado zero; CI disponível e assinatura de código não garantidos sem custos. Revisar a decisão após prova de build e paridade. Não criar nova camada de infraestrutura SaaS nem reimplementar todos os coletores antes dessa prova.
