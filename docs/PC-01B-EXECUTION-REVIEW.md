# PC-01B — Dependências, fronteiras de execução e plano de validação
2026-12-15 | PARCIAL — auditoria estática aprofundada, não aprovação de integração.
Complementa PC-01A. Upstream CPU ZeeZ fixado em 1dd83816243d00e31e588fc68fbc3f66a6c998aa.

## Dependências e evidência externa
- Cargo.lock: 425 entradas; 422 de registry, todas com checksum declarado; 3 locais; nenhuma entrada git+. Inventário em [CSV](evidence/PC-01B-cpuzeez-lock-inventory.csv). Não é SBOM completo: inclui todos os alvos/features do lockfile, não a closure Windows headless; não verifica bytes nem licenças transitivas.
- [deny.toml](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/deny.toml) usa all-features, política de fontes e licenças e três exceções de avisos de manutenção RustSec para zbus 5 em Linux. Não copiar exceções automaticamente.
- [Fuzz](https://github.com/joaoregis/cpuzeez/actions/runs/49373889911): 11 jobs concluídos com sucesso, inclusive SPD, SMBIOS e PCI. [Nightly](https://github.com/joaoregis/cpuzeez/actions/runs/49354142463): 1 job soak concluído com sucesso. Ambos na revisão fixada segundo API. Não são testes executados por nós. A consulta específica de runs CI por workflow não foi permitida pelo conector.
- [THIRD_PARTY](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/THIRD_PARTY.md) e [pins](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/packaging/pins.txt): fornecedor declara PawnIO installer 2.2.0 proprietário redistribuível, módulos 0.2.11 LGPL-2.1-or-later, PresentMon 2.6.0 MIT; versões e hashes declarados, não verificados por download. Excluir os três do primeiro spike. Revisão jurídica/transitiva e segurança de drivers pendentes.
- StressLab: https://stresslab.dev/ e https://sourceforge.net/projects/stresslab/files/ documentam fontes e motores; versão/hash imutáveis e dependências ainda não verificados. Não adotar executável publicado. Não duplicar investigação de testes já cobertos por CPU ZeeZ enquanto não houver lacuna demonstrada.

## Achados estáticos e critérios de bloqueio
| ID | Evidência | Decisão |
|---|---|---|
| B01 | [core](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/crates/core/src/lib.rs#L1-L7) separa lógica pura e proíbe unsafe no crate | Primeiro ponto de reutilização; não confundir com segurança do binário/platform. |
| B02 | [main](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/src/main.rs#L159-L203) e [coleta](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/src/main.rs#L101-L119) | CLI permite exportação e também operações administrativas/atualização; inventário geral coleta muitas categorias. Avaliar coletor seletivo, minimizar dados; não expor CLI arbitrária. |
| B03 | [stress](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/src/gui/stress.rs#L175-L262) | Proteção depende do tick GUI, auto_stop e presença de temperatura. Falta de leitura não encerra carga por si só nesse trecho. Supervisor fora da GUI, sensores recentes obrigatórios, falha fechada. |
| B04 | [benchkit](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/src/benchkit.rs#L146-L175) e [GPU](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/src/gpubench.rs#L73-L79) | Cancelamento cooperativo, wait sem prazo, poll GPU indefinido. Usar processo dedicado e watchdog com encerramento limitado; validar driver/TDR separadamente. |
| B05 | [diskbench](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/src/diskbench.rs#L59-L104) e [direct_io](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/crates/platform/src/direct_io.rs#L56-L63) | Nome fixo e open sem exclusividade; guard apaga caminho mesmo em erro. Não executar original em pasta compartilhada; criar diretório privado, arquivo exclusivo e limpar só o que foi criado. Limitar bytes e tempo; bloquear se saúde desconhecida/crítica. |
| B06 | [main](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/src/main.rs#L22-L24) e [GPU](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/src/gpubench.rs#L12-L14) | GPU condicionada a GUI e usa wgpu via eframe. Build headless não entrega GPU; extrair wgpu apenas quando necessário. |
| B07 | [driver](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/docs/windows-pawnio.md#L93-L103) e [THIRD_PARTY](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/THIRD_PARTY.md) | Hardware avançado tem dependência de driver; sem leitura, declarar indisponível. Não instalar, elevar ou enfraquecer EDR. |
| B08 | [exportação](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/src/main.rs#L246-L264) | Escrita por caminho arbitrário e erro emitido em stderr; não assumir exit zero como sucesso. Validar arquivo novo, esquema, limites e status. |

## Caminho mínimo para reduzir retrabalho
A. Prova read-only de inventário, sem GUI, admin, driver, stress, atualizador, benchmarking de escrita, rede no runtime ou integração SaaS. Reutilizar core e coletores selecionados por evidência; avaliar CLI como instrumento de comparação, não como API estável do produto.
B. Um contrato de evidências independente do fornecedor (origem + versão, timestamp UTC, identidade local do componente, métrica, unidade, estado, motivo e valor somente quando observado; não confundir cobertura com saúde). Isso permite trocar um coletor sem reescrever interface/regras.
C. Antes de aprovação PC-02: obter source fixado em ambiente descartável sem credenciais; revisar scripts de build e dependências; cargo metadata --locked --no-default-features com filtro Windows x64; gerar SBOM e cargo deny/audit com base datada; build headless com cargo build --locked --offline --no-default-features após preparação controlada das dependências; testes puros em isolamento. Nunca executar ferramentas de carga como parte automática dos testes no ambiente corporativo.
D. Validação Windows autorizada: inventário e exportação comparados com CIM e ferramentas independentes; máquinas Intel/AMD e diferentes discos quando disponíveis; sem admin primeiro; registrar campos indisponíveis, discrepâncias e unidade. Não alegar precisão global. Testar permissões negadas, timeout, saída parcial, processo travado e relatório sem dados.
E. Benchmarks e stress somente após gate específico: preflight de saúde, temperatura/idade da amostra, recursos livres, consentimento, limite de duração/carga, cancelamento e isolamento por processo; nada de carga combinada em produção. Validar sensores da GPU correta em sistemas multi-GPU.

## Gate
| Item | Estado |
|---|---|
| Revisão fixa e inventário do lock | Evidência coletada |
| Inspeção seletiva das superfícies críticas | Evidência coletada, não exaustiva |
| CI externo | Fuzz e Nightly confirmados |
| SBOM Windows headless / advisories e licenças | Pendente |
| Build e testes independentes | Bloqueado no ambiente atual: Linux sem cargo/rustc, sem DNS para github.com, sem PowerShell; não executado |
| StressLab fonte fixa | Pendente |
| Validação real Windows | Pendente |
| PC-02 e distribuição | Não aprovadas |

Nenhum código externo executado, instalado ou integrado. Decisão provisória: priorizar spike read-only de CPU ZeeZ e deixar StressLab/driver/GPU para lacunas comprovadas. Manter PC-01 aberta. Não criar novas camadas de infraestrutura ou fork completo antes de medir a prova de conceito.
