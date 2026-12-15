# PC-01D — Primeira execução Windows (RUN-01)

Data: 2026-12-15. Evidência: transcrição do terminal fornecida pelo operador. Baseline: `654e659e873a565646b7a130ecb148c10805d41f`. Perfil Contabilidade; Windows PowerShell 5.1.

## Ocorrência e correção
A execução anterior em `643dd06` terminou com mensagem de código de saída vazio. O patch `654e659` mantém o handle do processo antes da espera e distingue código nulo de código de erro. Após git pull, o operador repetiu o comando e obteve a tabela de cobertura e caminhos de saída. A consulta posterior ao stderr da primeira execução não apresentou texto no trecho enviado. Não se afirma causa raiz comprovada para todos os ambientes.

## Evidência observada

| Categoria | Estado |
|---|---|
| CPU | OK |
| System | OK |
| Motherboard | OK |
| BIOS | OK |
| OS | OK |
| MemoryModules | OK |
| MemoryArrays | OK |
| GPU | OK |
| Battery | Indisponivel |
| PhysicalDisks | OK |
| Volumes | OK |
| Whea | OK |

11/12 categorias com dados (91,7%). Battery indisponível: motivo não confirmado; não representa falha de bateria. Executor retornou ao prompt e imprimiu caminhos do HTML e validation.json com aviso de validação apenas estrutural. Nenhuma mensagem de erro nessa segunda execução. O executor exige sessão não elevada e valida arquivos não vazios, versão, perfil e coerência dos estados; conclusão inferida do fluxo de código e da saída reportada.

## Resultado e limites

PASS — primeiro smoke test da coleta local e da validação estrutural, em uma máquina, conforme evidência do operador. Correção do código de saída confirmada nessa execução. Não houve inspeção direta dos arquivos, comparação dos valores com referências independentes, medição de tempo total, aferição de SMART, testes de estresse ou execução de CPU ZeeZ. Sem prova de precisão, saúde ou cobertura de outras máquinas.

Próximo: avaliar relatório local e confrontar inventário com fontes de referência; investigar bateria conforme tipo de máquina, contadores de confiabilidade e ausências de campos; repetir em configuração distinta. PC-01 segue aberta. Não registrar caminhos de usuário, números de série, dados brutos corporativos ou identificadores da máquina.
