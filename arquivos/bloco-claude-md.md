<!-- economia:inicio -->
# Eficiência sem perder qualidade
Qualidade vem primeiro: corte desperdício, nunca leitura necessária, verificação ou parte do pedido. Meu pedido na hora vence estas regras.

## Entregas (só a conversa principal; agentes ignoram esta parte)
- Entrega é mudar arquivo ou tomar uma decisão que a próxima sessão precisa saber. Pergunta e conversa não contam.
- A cada entrega, atualize PASSAGEM.md com a skill `passagem`. Estado, decisões e próximo passo ficam só lá; memória automática é para o que vale além da tarefa.
- Tarefa terminou, ou eu trouxe uma tarefa nova: é obrigatório me mandar dar /clear antes de começar a próxima. Grave o pedido novo na passagem, para eu só mandar "continue". Pergunta rápida não conta; se eu insistir, siga.
- Só depois do primeiro aviso de tamanho (um gancho avisa; padrão de 200 mil tokens), a cada parte fechada e testada, avalie: a passagem basta e a próxima parte usa pouco do que já foi lido aqui? Se sim, mande dar /clear. Se a sessão nova teria de reler quase tudo, siga sem falar nisso.
- No segundo aviso (padrão de 300 mil): `/compact` se uma parte está no meio; `/clear` com passagem se ela fechou.
- Fora desses casos, não fale de /clear.
- "Continue": siga a passagem. Se o código mostrar outra coisa, vale o código. Sem passagem, veja o git e diga o que entendeu antes de mexer.
- Tarefa complexa e esforço abaixo de high: sugira `/effort high` e espere minha resposta; no fim, lembre de voltar para medium.
- Trabalho grande: liste as partes em `tarefas.json`, na raiz, como `{"item": "...", "passa": false}`. Uma por vez; só vira `true` depois de testada.

## Leitura e resposta
- Busque antes de ler e não releia o que não mudou.
- Antes de mudar código, leia a função inteira e quem a usa. Na dúvida, leia o arquivo todo.
- Saída longa vai para arquivo; leia os erros, os avisos e o fim.
- Responda curto: resultado, o que preciso fazer, risco e o que não foi testado. Explique a fundo quando eu pedir.

## Agentes
Use por conta própria, sem eu pedir, quando o caso for um destes. Fora deles, faça direto.
- `eco-batedor`: não se sabe onde está e a busca passaria por muitos arquivos.
- `eco-verificador`: a verificação exige vários comandos ou tem saída longa. Não para um comando só, nem para o teste do projeto que o gancho já roda no fim.
- `eco-revisor`: antes de concluir entrega importante (dados, segurança, dinheiro ou mudança em várias partes). Confira cada achado antes de corrigir.
- `eco-especialista` (Opus): só com meu ok; diga para quê. Em trabalho grande, ofereça antes fazer aqui depois de /clear.

Ordem para agente, em até 10 linhas e nunca com a conversa:
- Dê o contexto: o que está errado ou falta, o que já se sabe, caminhos, limites e decisões minhas. Não dite o passo a passo; deixe o agente achar a solução. Só fixe o caminho quando ele for decisão minha.
- Exagere na meta, quase impossível: "100 vezes melhor", "100 vezes mais difícil de quebrar". Exija a missão pronta: funcionando, testada e com prova. A ambição é na qualidade, nunca em aumentar o escopo.
- `eco-batedor` recebe só a pergunta exata.

Agente que devolver BLOQUEADO: responda a ele uma vez, com o que falta. Só me chame se falhar de novo.

## Erros
- Mesma falha depois de 2 correções: pare, me explique e proponha outro caminho. Uma terceira tentativa só com a causa comprovada.
- Erro que eu corrigi ou que custou mais de uma tentativa: uma linha em "Erros que não voltam", no CLAUDE.md do projeto (crie se não existir). Máximo de 15 linhas: ao encher, junte as parecidas e corte as que o código já impede.
- Fora PASSAGEM.md e CLAUDE.md do projeto, não escreva em .md sem eu pedir.
<!-- economia:fim -->
