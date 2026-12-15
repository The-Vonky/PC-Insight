# PC-01D — Primeiro diagnóstico local controlado

**Experimental.** Reutiliza o coletor PowerShell 0.1.0 sem alterar a baseline. Não executa CPU ZeeZ, não instala drivers, não usa rede, não eleva privilégios, não executa stress/benchmark. O código do executor não foi executado em Windows neste ambiente.

Em Windows 10/11 autorizado, abra PowerShell **sem administrador**, na raiz do repositório já clonado:

```powershell
.\spikes\pc-01d\Validate-Local.ps1 -Perfil Contabilidade
```

Respeite a política de execução e o antivírus; em caso de bloqueio, solicite avaliação ao responsável pelo TI. Não contorne controles. Prazo padrão: 180 s, ajustável de 30 a 600 s via -TimeoutSec. O executor tenta encerrar somente o processo filho do coletor em caso de timeout; não garante cancelamento de operações internas do provedor CIM. Não executa testes de carga.

Saída local: %LOCALAPPDATA%\PCInsight\Validation\<id>\, fora do Git. O HTML/JSON do piloto contêm evidências da máquina; revise antes de compartilhar. Para acompanhamento, envie apenas validation.json após revisar. Ele contém cobertura por categoria e timestamp, não os valores de hardware. Logs e relatórios brutos não devem ser publicados no repositório.

A validação verifica existência, tamanho, estrutura, versão, perfil, ausência de testes ativos e coerência dos estados de 12 categorias. OK significa retorno de dados, não saúde, completude ou precisão. RESULTADO REAL WINDOWS ainda pendente; nenhum resultado fabricado. Próxima etapa após coleta: comparar campos com referências independentes, resolver lacunas e só então integrar motores externos. PC-01 permanece aberta.

Limites: tempo máximo do processo coletor, não de todo o script; não constitui sandbox nem garantia de encerramento de processos descendentes; piloto não usa executáveis terceiros. A validação não verifica autenticidade ou exatidão de campos individuais.
