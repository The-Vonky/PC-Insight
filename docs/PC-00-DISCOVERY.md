# PC Insight | PC-00 — Discovery
Data: 2026-12-15 | Revisão 1 | Status: levantamento documental inicial concluído; seleção bloqueada até PC-01.

## Objetivo e decisões provisórias
Produto Windows x64, local/offline, sem conta nem serviços pagos no MVP. Reutilizar motores existentes, não adotar automaticamente a interface, pontuação ou ações de manutenção dos upstreams. Núcleo comercial independente; integração empresarial posterior. Preservar o piloto PowerShell 0.1.0 como baseline. Não executar ferramentas de terceiros em máquinas corporativas sem aprovação. Nenhum upstream foi compilado ou executado nesta missão.

## Registro de candidatos
Fontes públicas consultadas em 15/12/2026; licenças declaradas não equivalem a aprovação de dependências e redistribuição.

| ID | Fonte | Papel | Licença declarada | Decisão provisória |
|---|---|---|---|---|
| C01 | https://github.com/joaoregis/cpuzeez | Núcleo Rust, inventário, sensores, benchmarks, estabilidade, SMART, JSON | MIT ou Apache-2.0; PawnIO e módulos separados | Auditar primeiro |
| C02 | https://github.com/unupunct/SPECS | Núcleo .NET 8/WPF, inventário, saúde, benchmarks CPU/RAM/disco, relatórios | MIT; LHM MPL-2.0 | Alternativa; histórico público reduzido |
| C03 | https://sourceforge.net/projects/stresslab/files/ | Testes de estresse CPU/GPU/RAM/VRAM, motores nativos | MIT declarado; verificar cada componente | Complemento; auditar instaladores e binários |
| C04 | https://github.com/unupunct/Windows-Diagnostic-Suite | Eventos, latência DPC/ISR, drivers, falhas Windows | MIT declarado | Extrair apenas diagnóstico |
| C05 | https://github.com/unupunct/System-Health-Center | Indicadores de saúde e evidências | A confirmar em commit | Referência; cobertura de hardware limitada declarada |
| C06 | https://github.com/LibreHardwareMonitor/LibreHardwareMonitor | Sensores | MPL-2.0 | Alternativa modular; revisar driver |
| C07 | https://github.com/smartmontools/smartmontools | SMART SATA/SAS/NVMe e JSON | GPL-2.0 (ver arquivos individuais) | CLI separada; revisão GPL antes de redistribuir |
| C08 | https://github.com/microsoft/diskspd | Benchmark de disco | MIT | Referência e motor opcional; teste apenas em arquivo dedicado |
| C09 | https://github.com/strix-tool/strix-inspector | Inventário/JSON offline | MIT declarado | Alternativa para coleta |
| C10 | https://github.com/paulchirila2026/SMDWin | Suite e testes | GPL-3.0 | Referência funcional, não copiar código sem decidir licença; inclui manutenção e rede |
| C11 | https://github.com/GpuZelenograd/memtest_vulkan | Integridade VRAM | zlib | Complemento opcional |
| C12 | https://github.com/GameTechDev/PresentMon | Medição de frame times | MIT declarado | Complemento; não gera carga gráfica |

## Evidência documental
- CPU ZeeZ: README e Cargo.toml públicos; CLI e JSON, GPU via wgpu, testes de estabilidade com limite de temperatura, suporte português. Driver PawnIO opcional na instalação MSI, marcado por padrão segundo README; módulos separados. https://github.com/joaoregis/cpuzeez/blob/main/README.md e https://github.com/joaoregis/cpuzeez/blob/main/Cargo.toml
- SPECS: arquitetura de serviços de armazenamento, sensores, benchmarks e relatórios. Benchmark de CPU por SHA-256 e disco via arquivo temporário; resultados indicativos. Não foi identificado benchmark gráfico real na documentação consultada. https://github.com/unupunct/SPECS/blob/main/docs/ARCHITECTURE.md
- StressLab: documentação lista executáveis nativos e componentes externos; precisa de verificação de origem, código, licenças e build. https://sourceforge.net/projects/stresslab/files/
- SMDWin: beta; notas de benchmarks provisórios, mudanças opcionais de configuração e recursos de rede. https://github.com/paulchirila2026/SMDWin
- Piloto existente: README do ZIP pc-insight-v0.1.0 declara que não roda benchmarks, não usa drivers adicionais e ainda não foi validado em Windows.

## PC-01 — auditoria comparativa (próxima missão)
1. Fixar SHA de commit, versão, URL, data, árvore e hash de cada artefato. Priorizar C01 e C02; depois C03 se necessário. Não executar binários remotos.
2. Examinar licença raiz, arquivos individuais, dependências transitivas, SBOM, avisos e obrigações de redistribuição. Registrar licença do driver separadamente.
3. Inspecionar código e cadeia de build: downloads, execução de processos, caminhos de escrita, telemetria, atualização, elevação, drivers, acesso a disco bruto, alterações no sistema, secrets e PII. Usar ambiente isolado e sem rede após aquisição das dependências; nenhum segredo real.
4. Mapear módulos e seus contratos; identificar CLI ou biblioteca reutilizável, cobertura, erros, timeouts, cancelamento, unidades, IDs de dispositivos e estados indisponíveis. Distinguir GPU benchmark, GPU stress e VRAM test.
5. Executar testes estáticos e fixtures; só depois compilar e testar em Windows de laboratório autorizado. Gerar logs, hashes e resultados por gate. Não rodar stress em VM como evidência de desempenho físico.
6. Validar comparação em hardware real: Intel/AMD, iGPU/dGPU, HDD/SATA/NVMe, desktop/notebook, com e sem admin; incluir dispositivo que não expõe sensor. Comparar inventário e atributos com fonte independente (firmware, fabricante, ferramentas autorizadas). Repetir benchmarks sob condições registradas; não comparar scores de algoritmos diferentes.

## Rubrica (não pontuada nesta missão)
Cobertura funcional 25; segurança e isolamento 25; precisão demonstrada 20; integração e manutenção 15; licença e redistribuição 15. Escala por critério: 0 sem evidência, 1 insuficiente, 2 parcial, 3 adequado, 4 forte, 5 demonstrado. Pontuação = soma(peso * nota/5). Gates obrigatórios prevalecem: licença aceitável; sem ações não autorizadas; controle de carga e cancelamento; dados ausentes explícitos; builds rastreáveis; privacidade. Não selecionar com gate obrigatório pendente.

## Contrato mínimo do núcleo PC-03
Entrada: perfil de uso, modo (rápido/completo/estresse), consentimento de testes ativos, orçamento de tempo/carga, ambiente. Saída JSON versionada: id de execução, timestamps, versão/commit de motores, observações com unidade/fonte/estado, teste e condições, erros, alertas e recomendações com evidências. Estados: measured, unavailable, unsupported, denied, error, skipped. Sem converter ausência em zero. Saúde, desempenho e adequação são dimensões distintas. Alertas críticos não podem ser ocultados por médias.

## Segurança do piloto
Modo rápido somente leitura e sem driver novo. Stress exige autorização explícita, telemetria adequada, limites definidos para hardware, timeout e cancelamento de árvore de processos. Sem teste de escrita em discos com sinais críticos; nenhum alvo de disco bruto, arquivos de usuário ou partições. Não alterar BIOS, plano de energia, antivírus ou Windows. Sem upload, serial/hostname/IP/usuário omitidos por padrão. Revisar relatórios antes de compartilhar. Assinatura de código e eventual custo de distribuição comercial são pendências, não prometer custo zero de produção.

## Entregáveis / gates
PC-00: inventário documental e hipóteses (este documento). Não é pesquisa exaustiva nem auditoria.
PC-01: evidências de fonte, segurança, licenças, builds e laboratório; pendente.
PC-02: ADR comparativo selecionando núcleo ou combinação de módulos; pendente.
PC-03: PoC offline que gera JSON real sem modificar o sistema; pendente.
PC-04: validação física reproduzível; pendente.
PC-05: recomendações com evidência e perfil de uso; pendente.
PC-06: interface Speedtest; pendente.
PC-07: piloto corporativo autorizado; pendente.
PC-08: gestão de parque; pendente.
