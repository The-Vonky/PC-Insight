# PC Insight — instruções de engenharia

Adoção operacional dos princípios do Orquestrador Mestre Universal v3.0, conforme prosseguimento autorizado em conversa de 16/12/2026. Aplicação ao produto pessoal independente; não importar alçadas ou dados institucionais da Contar Brasil. Este resumo não reproduz o documento corporativo. Fonte de estado: GitHub privado, docs/STATUS.md, ADR-001 e Issue #1.

- Ler baseline, candidata, Issue e evidências pertinentes antes de alterar. Não expandir escopo sem valor verificável.
- Usar branch/PR de missão, revisão proporcional e evidência do SHA exato. Escrita de candidata e documentação da missão autorizadas; merge, deploy, exclusão, mudanças de proteção, despesa, elevação, dados reais e liberação de carga não presumidos. Sem force push. Não transmitir dados corporativos.
- Separar implementado, compilado, testado, integrado, homologado e publicado. Evidência relatada não equivale a reprodução independente.
- Preservar protótipo PowerShell como referência. C# puro antes da expansão; ADR-001 condicional. Sem instalação de SDK na estação corporativa.
- Estado ausente não é zero, saudável ou adequado. Sem pontuação fictícia ou compra automática. Stress e benchmark ativo bloqueados.
- CI CORE-02 só após decisão explícita sobre uso da franquia: workflow de PR reage a ready_for_review, não à criação do Draft; máximo 10 minutos configurados, não garantia de cobrança zero. Não acionar automaticamente.
- Registrar evidências e riscos por delta, atualizar Issue e STATUS; manter revisão independente distinta da execução. Nenhuma autoaprovação de gate crítico.
