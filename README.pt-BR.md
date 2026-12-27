<div align="center">

# CC-Token-Economizer

**Faça a cota do Claude Code durar mais, sem pedir um trabalho pior.**

[![Licença: MIT](https://img.shields.io/badge/licen%C3%A7a-MIT-4a4668)](LICENSE)
![Plataforma: Windows](https://img.shields.io/badge/plataforma-Windows-4a4668)
![PowerShell 5.1](https://img.shields.io/badge/PowerShell-5.1-4a4668)
[![Feito com IA](https://img.shields.io/badge/feito%20com%20IA-sim-d9a441)](#sobre-o-projeto)

[English](README.md) | Português

</div>

Este kit ataca três desperdícios: conversa longa demais, explicar tudo de novo a cada sessão e usar modelo caro em tarefa simples. A meta é gastar menos sem cortar leitura nem verificação.

**Serve para você se:**

- usa o Claude Code no **Windows**;
- quer as regras e os avisos **em português**;
- aceita que as regras valham para **todos os seus projetos**.

**Não serve** para Mac ou Linux. A economia ainda **não foi medida**.

[Diferenciais](#diferenciais) · [Instalar](#instalar) · [O que muda no seu computador](#o-que-muda-no-seu-computador) · [Remover](#remover) · [Sobre o projeto](#sobre-o-projeto)

## O que você ganha

- **Recomeçar sem explicar tudo de novo.** O Claude anota o andamento em um arquivo curto, o `PASSAGEM.md`, na pasta do projeto. Você digita `/clear` (limpa a conversa), escreve "continue" e ele segue a partir das anotações.
- **Saber quando limpar a conversa.** Quando ela cresce demais, o Claude avalia se vale usar `/clear` ou `/compact` (resume a conversa).
- **Ver o consumo na tela.** Uma barra embaixo mostra o modelo, o tamanho da conversa e, se o seu plano informar, o uso das últimas 5 horas e da semana. Exemplos:

  ![Quatro exemplos da barra: no ritmo, gastando rápido demais, conversa grande demais e tarefa pronta](docs/images/barra.png)

  *Textos gerados pelo script do kit, com números de exemplo.*

  "Folga" é quanto sobra da semana depois de guardar uma parte para cada dia que falta. Se passar do ritmo, aparece `ACIMA do ritmo`.
- **Gastar o modelo caro só quando você deixar.** Tarefas simples vão para agentes (ajudantes do Claude) em modelos mais baratos. Antes de criar um agente forte, o Claude Code pede a sua confirmação.
- **Não dar por pronto o que falha no teste.** Se o projeto tiver um teste cadastrado e algo mudar, o teste roda antes de o Claude encerrar. Se falhar, ele tenta corrigir até 3 vezes e, sem sucesso, avisa `NÃO ESTÁ PRONTO`.
- **Saber quanto cada agente gastou.** Os tokens (a unidade de consumo) de cada um ficam em `agentes.csv`, que abre no Excel.

| Agente | Para quê | Modelo |
|---|---|---|
| `eco-batedor` | achar coisas no código | Haiku |
| `eco-verificador` | rodar testes e verificações | Sonnet |
| `eco-revisor` | revisar uma entrega importante | Sonnet |
| `eco-especialista` | problema difícil e isolado | Opus, só com a sua aprovação |

## Diferenciais

Economizar, aqui, não é pedir respostas piores. É gastar menos com contexto repetido e exigir mais de cada chamada.

### 1. Pedidos ambiciosos para os agentes

O kit orienta o Claude a dar aos agentes uma meta quase impossível, e três deles já trazem essa cobrança nas próprias instruções:

| Agente | O que as instruções exigem |
|---|---|
| `eco-especialista` | "uma solução 100 vezes melhor e mais difícil de quebrar que a atual" |
| `eco-revisor` | "Parta de que existe um defeito escondido e tente derrubar a entrega de todo jeito" |
| `eco-verificador` | "Desconfie do que parece certo e procure a falha de todo jeito" |

A ambição vem com freio: vale para a **qualidade**, nunca para aumentar o escopo. O revisor não pode inventar problema, e o trabalho tem de voltar pronto, testado e com prova.

### 2. Contexto em vez de passo a passo

O agente recebe o que está errado, o que já se sabe, os caminhos, os limites e as suas decisões. O caminho da solução fica livre, para ele poder achar um melhor. A conversa inteira nunca vai junto: a orientação é usar até 10 linhas, e um pedido comprido demais é devolvido uma vez para ser encurtado.

### 3. Memória curta que não engessa

O `PASSAGEM.md` guarda objetivo, fatos, decisões e o que já falhou, em até 30 linhas. É contexto, não ordem: sugestão vai marcada como sugestão, e, se o arquivo e o código discordarem, vale o código.

### 4. `/clear` só quando compensa

Limpar a conversa cedo demais também custa, porque a sessão nova relê tudo. Por isso, no meio de uma tarefa longa, o Claude só recomenda `/clear` se uma parte fechou, as anotações bastam e a próxima parte usa pouco do que já foi lido.

### 5. Quem trava avisa, em vez de insistir

Depois de 2 tentativas sem sucesso, o agente para e devolve `BLOQUEADO`, com o que tentou, o erro e o que falta. O Claude responde uma vez e, se falhar de novo, chama você. Erro que custou caro vira uma linha no `CLAUDE.md` do projeto, para não se repetir.

### 6. O essencial não depende só da boa vontade do modelo

Instrução pode ser esquecida. Por isso, scripts cuidam de entregar as anotações na sessão nova, cobrar a atualização delas, pedir a sua aprovação para agente forte e rodar o teste cadastrado antes de encerrar.

Quer ver os textos? Os pedidos estão em [`arquivos/agents`](arquivos/agents) e as regras em [`arquivos/bloco-claude-md.md`](arquivos/bloco-claude-md.md).

## Instalar

Você precisa do Windows e do Claude Code já instalado e atualizado (versão 2.1.261 ou mais nova). O Git é opcional.

1. Nesta página, clique em **Code** e depois em **Download ZIP**.
2. **Extraia a pasta inteira** (botão direito no arquivo, "Extrair tudo").
3. Dê dois cliques em `INSTALAR.cmd`. Uma janela mostra o resultado e onde ficou o backup.

   ![Mensagem do instalador: kit instalado e o caminho do backup](docs/images/instalar.png)

4. Feche e abra o Claude Code.

Não há mais nada para configurar, a não ser que o seu modelo tenha [200 mil tokens de contexto](#se-o-seu-contexto-é-de-200-mil).

Para atualizar, baixe a versão nova e rode o `INSTALAR.cmd` de novo. Os seus ajustes no `config.json` e no `settings.json` são mantidos.

## O que muda no seu computador

Tudo fica na pasta de configuração do Claude Code, `C:\Users\<seu usuário>\.claude` (ou a indicada em `CLAUDE_CONFIG_DIR`). Antes de mexer, o instalador faz backup do que já existia.

| Onde | O que muda |
|---|---|
| `CLAUDE.md` (suas instruções gerais) | ganha um bloco entre `<!-- economia:inicio -->` e `<!-- economia:fim -->`; o resto fica |
| `settings.json` | liga os ganchos (scripts que o Claude Code roda sozinho) e **troca a sua barra de status** |
| `settings.json` | bloqueia os agentes `Explore` e `fork` |
| `settings.json` | define Sonnet para agentes sem modelo próprio e impede que um agente crie outro |
| `settings.json` | saída de comando com mais de 10 mil caracteres vai para um arquivo |
| `agents`, `skills`, `economia` | recebem os 4 agentes, a skill `passagem` e os scripts do kit |

**O jeito de o Claude trabalhar também muda.** Pelas regras do bloco, ele responde mais curto, pede `/clear` entre uma tarefa e outra, usa os agentes por conta própria e pode sugerir `/effort high` (mais raciocínio) em tarefa complexa.

**Nas pastas dos seus projetos** ele pode criar `PASSAGEM.md`, `tarefas.json` (lista de partes de um trabalho grande) e anotar erros no `CLAUDE.md` do projeto. Quando o projeto usa Git, só o `PASSAGEM.md` é deixado fora dos commits, desde que ainda não esteja neles.

Os scripts do kit rodam no seu computador e não enviam dados para fora.

## Remover

Dê dois cliques em `REMOVER.cmd`, na pasta que você baixou. Depois feche e abra o Claude Code.

- O bloco do `CLAUDE.md`, os ganchos, os agentes e a skill do kit saem.
- A barra de status e as configurações que o kit trocou voltam ao que eram. Se você já tinha um agente ou skill com o mesmo nome, ele volta.
- O que você mudou depois no `settings.json` e no `CLAUDE.md`, fora do bloco, fica. Edições feitas dentro do bloco ou nos arquivos do kit não ficam.
- Ficam na pasta `economia`: backups, `config.json`, `projetos.json` e o histórico dos agentes. Pode apagar se quiser.
- Os arquivos criados nos seus projetos, como o `PASSAGEM.md`, continuam lá.

## Ajustar

### Se o seu contexto é de 200 mil

Contexto é quanto o modelo consegue manter na conversa. Os avisos vêm ajustados para **1 milhão de tokens**. Com 200 mil, os dois avisos de conversa grande nunca aparecem. Abra `.claude\economia\config.json` no Bloco de Notas, troque estes dois valores e salve:

```json
"avaliarClear": 100000,
"avisoConversa": 150000,
```

### Todas as opções

| Opção | Padrão | O que é |
|---|---|---|
| `reservaPorDia` | 14 | % da semana guardada para cada dia até a cota renovar; 14 divide a semana por igual |
| `avaliarClear` | 200000 | tokens para o Claude começar a avaliar o `/clear` |
| `avisoConversa` | 300000 | tokens para avisar que é hora de finalizar |
| `passagemACada` | 100000 | tokens sem atualizar o `PASSAGEM.md` até o Claude ser cobrado |
| `conversaFria` | 50000 | tamanho mínimo para a barra avisar que a conversa esfriou (o cache venceu) |
| `maximoOrdem` | 6000 | caracteres de um pedido a um agente antes de ser devolvido uma vez |
| `testeLimite` | 120 | segundos que o teste pode levar (máximo de 130) |
| `testeVezes` | 3 | tentativas de correção de um teste que falha |

### Cadastrar o teste de um projeto

Em um projeto com Git ou `CLAUDE.md`, o Claude sugere um comando e só cadastra com a sua aprovação. Se preferir fazer à mão, crie `.claude\economia\projetos.json`:

```json
{
  "C:/projetos/meu-site": "npm test"
}
```

O comando nunca é lido de dentro do projeto, para que um projeto baixado da internet não execute nada sozinho.

## Limites

- As regras são instruções para o Claude: ele pode deixar de seguir alguma.
- Quanto se economiza depende do seu uso, e ainda não há medição publicada. O efeito dos pedidos ambiciosos na qualidade também não foi medido.
- O uso de 5 horas e da semana só aparece quando o Claude Code informa, o que depende do plano.
- Ao abrir a sessão, o `PASSAGEM.md` só é entregue se foi alterado nos últimos 14 dias, e só os primeiros 3.000 caracteres.
- O kit lê o histórico local do Claude Code. Uma atualização do programa pode mudar o formato e exigir ajuste.

## Sobre o projeto

Projeto de portfólio de João. Ele definiu o problema, as regras, as decisões e aprovou cada etapa; o código foi escrito com o Claude Code.

Feito em PowerShell, que já vem no Windows, para não exigir outra instalação. Algumas decisões do projeto:

- **Dá para voltar atrás:** backup antes de instalar e remoção que respeita o que você mudou nas configurações.
- **Não mexe em configuração inválida:** com o `settings.json` quebrado ou um arquivo em codificação antiga, o instalador para sem alterar nada e explica o que fazer.
- **Você decide o gasto maior:** agente forte pede confirmação.
- **Testável sem risco:** os testes instalam e removem o kit em pastas temporárias, sem tocar no seu `.claude`.

| Onde olhar | O que há |
|---|---|
| [`instalar.ps1`](instalar.ps1) | instalação e remoção |
| [`arquivos/`](arquivos) | ganchos, barra de status, agentes e regras |
| [`testes/testar-kit.ps1`](testes/testar-kit.ps1) | testes do instalador e dos ganchos |

Para rodar os testes, na pasta do kit:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File testes\testar-kit.ps1
```

## Licença

[MIT](LICENSE). Feito por [João Lucas](https://github.com/joaolucasavm). Projeto independente, sem vínculo com a Anthropic.
