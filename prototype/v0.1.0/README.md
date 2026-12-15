# PC Insight — piloto 0.1.0

Protótipo experimental de coleta local para Windows 10/11, com PowerShell 5.1+. Não é uma versão validada nem um instalador comercial. Não usa IA, rede, telemetria, drivers adicionais ou dependências de terceiros. Não altera configurações; grava apenas os relatórios locais e a pasta de saída.

## Executar

1. Extraia o ZIP. Abra um PowerShell comum na pasta extraída (não é necessário iniciar como administrador para o primeiro teste).
2. Execute ` .\PC-Insight.ps1 -Perfil Contabilidade ` (sem as crases). Perfis: Administrativo, Contabilidade, Desenvolvimento, Gaming, Edicao, IA.
3. Abra `diagnostico.html` dentro da nova subpasta de `relatorios`. O JSON contém os dados e estados da coleta.

Se a política de execução ou o antivírus bloquear o script, não desative controles. Solicite avaliação/autorização do TI. Alguns contadores exigem permissão ou suporte do driver; campos ausentes são indicados como indisponíveis. O comando não executa benchmarks nem stress.

## Testar as regras sem acessar hardware

` .\tests\Test-Rules.ps1 `

Os quatro casos são fixtures artificiais usadas exclusivamente em testes. Nenhum dado fictício é inserido no relatório real. Os testes não foram executados no ambiente de criação (Linux sem PowerShell). A coleta precisa ser validada em Windows antes de uso corporativo.

## Limitações

- Inventário inicial por CIM; não é uma leitura exaustiva de todos os componentes. Não coleta VRAM, temperaturas completas, saúde detalhada da bateria ou atributos SMART brutos.
- Get-PhysicalDisk e Get-StorageReliabilityCounter dependem de suporte do Windows e do controlador. Estado Healthy não prova ausência de defeitos.
- RAM: referências heurísticas e provisórias, sem calibração. Nenhuma peça específica é recomendada. Eventos WHEA não provam componente defeituoso.
- Nenhuma pontuação global é gerada, pois não há benchmark calibrado nem cobertura de saúde suficiente.
- O relatório evita nomes de usuário, hostname, serial e IP; ainda inclui modelos de componentes e timestamps. Revise antes de compartilhar. Não roda em segundo plano.
- Sem garantia de tempo máximo de execução para todos os cmdlets de armazenamento; cancelamento global, isolamento e timeout por processo são requisitos do futuro produto.

Veja `docs/FOUNDATION.md` para a proposta de arquitetura e os gates de desenvolvimento.
