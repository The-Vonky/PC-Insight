# PC Insight — fundação v0.1.0

## Objetivo
Diagnosticar saúde observável, capacidade medida e adequação ao trabalho, com recomendações rastreáveis de manutenção e upgrade. Produto independente, local-first, Windows 10/11 x64 inicialmente. Integração empresarial depois. Investimento inicial zero como restrição de prototipagem, não garantia de operação comercial sem custos.

## Levantamento documental — 15/12/2026
Candidatos ainda não auditados ou incorporados:
- SPECS (MIT declarada): https://github.com/unupunct/SPECS — inventário, relatórios, benchmarks, sensores. Prioridade para avaliar como base C#.
- StressLab (MIT declarada): https://stresslab.dev/ e https://sourceforge.net/projects/stresslab/files/ — stress CPU/GPU/VRAM/RAM e demais testes. Prioridade para estudar motores e verificar fonte/licenças de componentes.
- Strix Inspector (MIT declarada): https://github.com/strix-tool/strix-inspector — alternativa de inventário sem elevação automática.
- SMD Win (GPL-3.0-or-later): https://github.com/paulchirila2026/SMDWin — referência funcional, não copiar para núcleo proprietário sem resolver obrigações GPL.
- LibreHardwareMonitor (MPL-2.0): https://github.com/LibreHardwareMonitor/LibreHardwareMonitor — sensores. Auditar drivers e acesso privilegiado.
- DiskSpd: https://github.com/microsoft/diskspd — armazenamento; somente alvo de arquivo temporário isolado, com limite de escrita e espaço livre.
- smartmontools: https://www.smartmontools.org/ — SMART/NVMe. Revisar GPL e forma de distribuição.
- memtest_vulkan: https://github.com/GpuZelenograd/memtest_vulkan — integridade de VRAM; validar licença e suporte.

Não é auditoria jurídica ou de código. Congelar versão/commit, SBOM, proveniência, licença transitiva, riscos de binários e comportamento antes da adoção. Preferir reaproveitamento via interfaces estáveis, sem executar código não revisado em PCs corporativos.

## Arquitetura proposta, sujeita a ADR após auditoria
- Núcleo .NET/C# inicialmente (proximidade com SPECS e LibreHardwareMonitor), UI independente. Avaliar WPF versus Tauri/WebView somente após prova técnica; não introduzir Rust/Node sem necessidade.
- Coletores read-only, adaptadores de teste isolados, orquestrador com cancelamento/timeout, regras determinísticas e saída JSON versionada.
- Resultados de sondas: OK, indisponível, não executado, falha e, para testes, interrompido; registrar fonte, unidade, timestamp e limitações. A versão piloto implementa apenas OK/indisponível nas sondas.
- Saúde (alertas prevalecem), desempenho (métricas medidas e baseline versionado), adequação (perfil e carga real), confiança/cobertura. Não calcular score com falta crítica de dados.
- IA opcional apenas para síntese, não para decidir saúde. SQLite, API e dashboard em fases posteriores.

## Gates
G0 — levantamento: comparar candidatos, reproduzir build, auditar licenças e segurança. Nenhuma dependência de terceiros aprovada neste estágio.
G1 — coleta: validar piloto em máquinas autorizadas (desktop, notebook, HDD/SSD/NVMe, GPU integrada/dedicada, usuário comum/admin autorizado). Comparar dados com referências do fabricante e ferramentas aprovadas. Registrar divergências, ausências e cobertura. Não executar stress no piloto.
G2 — benchmarks: testes repetíveis com condições registradas; arquivo temporário, limites de I/O, cancelamento, sem acesso de escrita ao dispositivo bruto. CPU/GPU/VRAM/RAM separados; não confundir benchmark com integridade.
G3 — stress: opt-in explícito; preflight, sensores críticos disponíveis, limites específicos do componente, watchdog independente e encerramento do processo; não executar em máquina com suspeita de falha de disco ou produção ativa. Não automatizar PSU/transientes no MVP. Verificar recuperação e falhas injetadas.
G4 — recomendação: perfis, métricas de uso real, fontes de compatibilidade oficiais, custo total e comparação antes/depois; sem recomendação específica quando houver dado insuficiente. Calibrar com máquinas reais e controlar versões.
G5 — desktop: UI de análise única, relatório legível, execução offline, pacote reprodutível e distribuição aprovada pelo TI. Assinatura de código pode gerar custo.
G6 — empresas: agente opt-in, identidade de dispositivo, isolamento entre organizações, RBAC, TLS, retenção e privacidade LGPD, histórico, prioridade de investimento e remanejamento. Sem captura de conteúdo, credenciais ou arquivos do usuário.

## Critério da primeira entrega
Um diagnóstico real por máquina contendo inventário, estado disponível de armazenamento, eventos WHEA e recomendações preliminares explicadas. Comparar com fontes locais confiáveis antes de aprovar. Pontuação e stress somente após gates próprios.

## Backlog imediato
1. Executar os quatro testes de regras em Windows.
2. Rodar piloto em computador pessoal/de laboratório; conferir HTML e JSON.
3. Revisar cobertura, erros de permissões, segurança e privacidade; medir tempo real.
4. Auditar código de SPECS, StressLab e Strix Inspector; decidir base por ADR.
5. Criar núcleo definitivo e testes automatizados com fixtures sanitizadas.
