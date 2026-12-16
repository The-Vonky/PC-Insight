# PC Insight — candidata portátil passiva (RC1)

Em Windows x64 autorizado, extraia todos os arquivos e abra `PC-Insight.cmd` como usuário comum. Selecione o perfil, analise e abra o relatório. Utiliza Windows PowerShell 5.1 e WinForms do Windows. Não requer Git, SDK, instalação, internet ou conta. Se a política corporativa bloquear scripts, não a altere.

Escopo: inventário, armazenamento informado pelo Windows, eventos WHEA limitados, telemetria passiva CPU/RAM/GPU, avaliação preliminar por perfil, relatório HTML/JSON local. Cancelamento interrompe o processo direto da coleta; não garante contenção universal. Prazo 300 s dependente da UI responsiva. Arquivos parciais podem permanecer locais. Nenhuma exclusão ou envio automático.

Exclusões: SMART avançado, CPUID nativo, ADL, sensores privilegiados, benchmarks, stress, pontuação, recomendações de compra e gestão de frota. Não confundir ausência de evidência com saúde. Dados permanecem em `%LOCALAPPDATA%\PCInsight`; revise antes de compartilhar.

Candidata experimental, não instalador ou executável assinado. Fluxo anterior demonstrado em uma estação; alterações RC1 aguardam teste, revisão e autorização de distribuição. Licença comercial do produto ainda não definida.
