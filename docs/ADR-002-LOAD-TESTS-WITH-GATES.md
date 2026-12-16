# ADR-002 — Benchmarks e stress liberados por gate (substitui "stress bloqueado")

Data: 2026-12-16 | Estado: PROPOSTA, depende de validação em Windows real.

## Decisão
O produto passa a ter motores de carga (CPU, RAM, disco) em `src/PCInsight.Engines`. A carga deixa de ser
"bloqueada por padrão" e passa a ser **liberada somente por gate** (`StressGate` + `SafetyGuard`, em `PCInsight.Core`):

| Controle | Implementação |
|---|---|
| Consentimento explícito | `--authorized` + `--consent ENTENDO`; sem isso o gate recusa |
| Sensor térmico obrigatório | sem sensor a carga é recusada; `--allow-no-sensor` limita a 60 s |
| Limite térmico | `SafetyGuard` aborta ao atingir `MaxTemperatureC` (padrão 90 C) |
| Watchdog independente | thread dedicada, fora da UI e do thread pool; aborta por prazo, temperatura ou sensor obsoleto |
| Prazo máximo | 30 min por motor (política) |
| Bateria | recusa se o notebook estiver na bateria |
| RAM | no máximo 50% da memória livre e 1 GiB de folga; só memória do próprio processo |
| Disco | um arquivo temporário na pasta escolhida, nunca disco bruto; mantém 10% livre; arquivo sempre removido |
| Resultado | dado ausente é `Unavailable`/`Cancelled`, nunca zero; `EvidenceTrust=NotVerified` |

Motivo de manter gates: carga sem proteção térmica pode danificar hardware e dados; é requisito de produto, não restrição burocrática.

## Reutilização de código aberto (sem retrabalho)
| Necessidade | Fonte pública | Licença | Forma de uso |
|---|---|---|---|
| Sensores (temperatura, clock, fan, tensão, energia) | LibreHardwareMonitor 0.9.6 | MPL-2.0 | NuGet `LibreHardwareMonitorLib`, opt-in (`--sensors`), requer admin. Temperatura/clock de CPU Intel exigem o driver **PawnIO**, instalado pelo usuário (https://pawnio.eu); o produto nunca o instala sozinho. Verificado: 0.9.4 embute WinRing0 (que não entregou sensores de CPU num Windows 11), 0.9.6 usa PawnIO |
| Inventário | WMI/CIM (`System.Management`) | MIT | passivo |
| SMART detalhado (próximo) | smartmontools | GPL-2.0+ | processo externo, não linkado |
| Disco avançado (próximo) | DiskSpd | MIT | processo externo, binário verificado por hash |
| CPUID | spike `pc-01j` (Rust) | próprio | já validado |

Revisão de licença antes de redistribuir qualquer binário de terceiros.

## Limites conhecidos
- O motor de RAM testa só a memória que o processo consegue alocar; não certifica toda a RAM física.
- Leituras de disco podem ser auxiliadas por cache fora do Windows; no Windows usa-se `NO_BUFFERING|WRITE_THROUGH`.
- Coletores Windows e LibreHardwareMonitor compilam, mas **ainda não foram executados em Windows real**.
- Stress de GPU, estabilidade longa e SMART completo ainda não existem (ver roadmap).

## Achados em hardware real (i5-8600K, Windows 11)
- Zonas térmicas ACPI (`MSAcpi_ThermalZoneTemperature`) NÃO servem de sensor de CPU: valores de 17 a 30 C, fixos, com limiar crítico incoerente numa zona. Não usar no watchdog.
- O gate só considera o sensor disponível com temperatura real da CPU; GPU ou disco sozinhos não bastam.
