# Roadmap — diagnóstico completo (estilo "speed test" para PCs)

Legenda: [x] feito e testado em Linux · [~] compila, falta validar em Windows · [ ] a fazer

## Inventário e saúde passiva
- [~] CPU, RAM (módulos), GPU, SO, volumes, discos físicos, bateria (WMI)
- [x] Regras puras: espaço livre, SMART/NVMe, temperatura, desgaste de bateria
- [ ] SMART completo via smartmontools (ATA e NVMe), integrado ao relatório
- [ ] Eventos WHEA, BSOD/minidumps, erros de disco e de driver (Event Log)
- [ ] Drivers desatualizados, Windows Update, integridade do SO (SFC/DISM somente leitura)
- [ ] Rede: velocidade de link, latência, perda
- [ ] Energia/bateria: ciclos, taxa de descarga, plano de energia

## Sensores
- [~] LibreHardwareMonitor: temperatura CPU/GPU, fan, tensão, clock, potência (opt-in, admin)
- [ ] Throttling: detecção por queda de clock sob carga + limite térmico/potência

## Benchmarks e stress
- [x] CPU: kernel determinístico com verificação de erro de cálculo
- [x] RAM: padrões verificados (walking ones, endereço, inverso, pseudo-aleatório)
- [x] Disco: sequencial, aleatório 4K QD1, latência p50/p99, verificação de dados
- [x] Gate de segurança + watchdog independente
- [ ] CPU multi-instrução (AVX2/AVX-512), single vs multi-thread, estabilidade longa
- [ ] RAM: latência, largura de banda por kernel, teste fora do SO (modo de boot)
- [ ] Disco: filas maiores (QD32), DiskSpd, sustentado (queda de SLC cache)
- [ ] GPU: carga 3D/compute, memória de vídeo, verificação
- [ ] Teste combinado CPU+GPU+RAM (estabilidade/PSU)

## Pontuação e relatório
- [ ] Referências versionadas de desempenho por modelo (sem nota inventada)
- [ ] Saúde, desempenho e adequação ao perfil como notas separadas
- [ ] Relatório JSON canônico + HTML offline; histórico local opt-in; comparação entre execuções
- [ ] Recomendações de upgrade com evidência e compatibilidade

## Distribuição
- [ ] Pacote portátil assinado, SBOM, LGPD; UI (a definir depois)
