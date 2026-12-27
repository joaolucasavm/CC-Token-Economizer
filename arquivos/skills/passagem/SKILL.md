---
name: passagem
description: Atualiza o PASSAGEM.md, o resumo curto que a próxima sessão recebe depois de /clear. Use a cada entrega ou quando o usuário pedir para passar o bastão.
---

`PASSAGEM.md` fica na raiz do projeto; um gancho já o mantém fora do Git, não mexa nisso. Limite: 30 linhas e 2.000 caracteres.

    # Contexto
    O que estamos tentando fazer e por quê.
    Decidido pelo usuário: ...

    # Feito nesta sessão
    - <o que mudou> (<arquivo>); <como foi testado>

    # Agora
    Situação: em andamento | terminada
    Onde parou. O que falta. O que já falhou e por quê.
    Sugestão de próximo passo: ... (pode seguir outro caminho)
    Ler primeiro: até 4 caminhos

Como gravar:
- **Primeira gravação desta conversa** (também depois de `/clear`): reescreva o arquivo. "Feito" recomeça só com o que esta conversa fez; o que ainda importa da passagem anterior sobe para "Contexto".
- **Gravações seguintes:** some uma linha em "Feito", sem apagar as outras, e atualize "Agora". Entrega pequena: só a linha.
- Encheu? Junte linhas parecidas de "Feito".

Regras:
- Contexto, não ordens: objetivo, fatos e decisões do usuário. Sugestão vai marcada como sugestão.
- Aponte arquivos, não copie conteúdo. Nada que o código ou o Git já mostrem. Omita o que estiver vazio.
- Nunca grave senha, chave ou token.
- O que está aqui não vai também para a memória automática.
- Não releia arquivos para escrever; use o que já sabe. Uma sessão sem contexto conseguiria seguir só com isto?

`Situação: terminada` só quando a tarefa inteira que o usuário pediu acabou, foi testada e nada se perde ao limpar. A barra embaixo da tela lê essa linha.

Quando falar de `/clear`:
- **Tarefa terminada:** encerre com uma das linhas abaixo.
- **Tarefa nova no meio da conversa:** antes de começar, grave em "Agora" o pedido novo, completo, e mande dar `/clear`.
- **Depois do primeiro aviso de tamanho** (um gancho avisa; padrão de 200 mil tokens), **com uma parte fechada e testada**: só mande dar `/clear` se a passagem basta e a próxima parte usa pouco do que já foi lido. Se teria de reler quase tudo, siga.
- **Depois do segundo aviso** (padrão de 300 mil tokens): diga que é hora de ir finalizando o assunto. No meio de uma parte, recomende `/compact`; se a parte fechou, `/clear` com passagem.
- **Outra entrega no meio da tarefa:** não fale de `/clear`. Grave a passagem e siga.

Linhas de encerramento:
- `Passagem em dia. Pode dar /clear e mandar "continue".`
- `Passagem em dia. Pode dar /clear e responder na sessão nova.` (só falta uma resposta do usuário)
- `Ainda não dê /clear: falta <o quê>.` (algo rodando ou pela metade)

Esperar resposta do usuário não impede o `/clear`: grave em "Agora" a pergunta completa, com as opções e o que fazer em cada resposta, para a sessão nova entender um simples "sim".
