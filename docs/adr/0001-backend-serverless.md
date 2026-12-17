# ADR 0001: Backend serverless da Sprint 6 em Terraform

- **Status:** Aprovado pelo residente em 17/12/2026, com a opção 3 da parte B.
- **Data:** 17/12/2026
- **Stack:** `infrastructure/terraform/stacks/02-backend-stack` (conta 043309356024, us-east-1)

Este ADR tem duas partes:

- **Parte A:** registra o que já está implementado e aplicado (66 recursos). Não há nada a implementar.
- **Parte B:** propõe uma melhoria ainda não implementada: avisar por e-mail quando houver mensagem na DLQ. A aprovação autoriza implementar só esta parte. O `apply` exige outra autorização, para o plano revisado.

## Contexto

A Sprint 2 definiu o backend do marketplace: Cognito, API REST, três Lambdas, DynamoDB, S3 e SQS com DLQ. O contrato está em SAM, em `infrastructure/catch-up/components/marketplace-backend.yaml`. A Sprint 6 recria esse backend em Terraform, com recursos novos, sem mudar a API nem o código das Lambdas.

Um pedido que falha 3 vezes vai para `residencia-f06-order-events-dlq` e ninguém é avisado. O comprador continua vendo "Pendente". A métrica `Errors` da Lambda também não serve de alerta: o `order-processor` captura o erro de cada mensagem e devolve `batchItemFailures`, então a invocação termina com sucesso.

## Requisitos

1. Manter as sete rotas da Sprint 2, todas autenticadas, e o CORS restrito ao frontend.
2. Processar pedidos de forma assíncrona, sem baixar o estoque duas vezes.
3. Dar a cada Lambda só as ações de que ela precisa.
4. Isolar o state desta stack.
5. Criar recursos só pelo Terraform, com o prefixo `residencia-f06-`.
6. **(Parte B)** Avisar uma pessoa quando a DLQ deixar de estar vazia.

## Escopo e não objetivos

**No escopo:** registrar a stack 02 e propor o aviso da DLQ.

**Fora do escopo:**

- Alterar as stacks 00 e 01, o catch-up ou o código das Lambdas.
- Migrar a `order-api` para `dotnet10`.
- Mudar `maxReceiveCount`.
- Reprocessar a DLQ automaticamente, criar dashboards ou outros alarmes.

---

## Parte A: decisões já implementadas

### Opções e decisões

Os arquivos abaixo ficam em `stacks/02-backend-stack/`.

| Decisão | Alternativa e trade-off | Onde está |
| --- | --- | --- |
| API REST com authorizer do Cognito nas 7 rotas; `OPTIONS` sem autenticação. Sem scopes, porque o frontend envia o ID token. | Com scopes, seria preciso enviar o access token e mudar o frontend. | `apigateway.methods.tf`, `apigateway.rest_api.tf`, `apigateway.cors.tf` |
| CORS também nas respostas de erro do próprio gateway (4XX e 5XX). Não está declarado no SAM. | Sem isso, o navegador esconde o 401 do frontend. | `aws_api_gateway_gateway_response.cors` |
| Novo deployment da API quando muda o hash dos recursos listados em `triggers`. | A lista é manual: um tipo de recurso esquecido não é publicado no stage. | `apigateway.deployment.tf` |
| Cliente Cognito sem secret, com login SRP. | Um secret não fica protegido em uma SPA. | `cognito.user_pool.tf` |
| Uma tabela DynamoDB sob demanda, com chave `pk` e recuperação pontual (PITR). | Sem índices, as listagens usam `Scan`. É simples, mas não escala. | `dynamodb.table.tf` |
| Bucket de imagens privado, acessado por URL pré-assinada. | Passar a imagem pela API consumiria Lambda e limite de payload. | `s3.images.tf` |
| Fila e DLQ com `maxReceiveCount = 3`, fiel à Sprint 2. | A AWS recomenda pelo menos 5. Com 3, uma falha temporária chega antes à DLQ. | `sqs.queues.tf` |
| Lotes de até 10 mensagens, com falha parcial. | Sem falha parcial, um erro faria o lote inteiro voltar para a fila. | `lambda.event_source.tf` |
| Três funções arm64, 256 MB, 15 s, X-Ray ativo. `order-api` segue em `dotnet8`. | `dotnet8` foi descontinuado em 10/11/2026; a criação será bloqueada em 29/07/2027. | `lambda.functions.tf` |
| Uma role por função, com policy inline. | O SAM usava policies CRUD prontas, mais amplas. | `iam.lambda_roles.tf` |
| Logs retidos por 30 dias (eram 14). | Mais tempo para investigar, com custo um pouco maior. | `cloudwatch.log_groups.tf` |

### Fluxo do pedido

1. O frontend envia `POST /orders` com o ID token. O API Gateway valida o token.
2. A `order-api` confere produto e estoque, grava o pedido como `pending`, publica o evento na fila e responde 202.
3. O `order-processor` lê a fila. Em uma única transação, baixa o estoque e muda o pedido para `processed`.
4. Se o pedido já estiver `processed`, ele não faz nada. Por isso, repetir a mensagem é seguro.
5. Se houver erro, só a mensagem com falha volta para a fila, após 90 segundos de visibilidade.
6. Depois de 3 recebimentos sem sucesso, o SQS move a mensagem para a DLQ, que a guarda por até 14 dias.

### Identidade e permissões

- **Usuário:** token do Cognito. O `sub` identifica comprador e vendedor.
- **Terraform:** profile `residencia-terraform-backend`, que assume `ResidenciaBackendTerraformProvisioner`.
- **Lambdas:** roles em `/residencia/runtime/`, limitadas pela boundary `ResidenciaBackendRuntimeBoundary`. A role de provisionamento não pode trocar essa boundary.

| Função | Acesso a dados |
| --- | --- |
| `catalog-api` | Tabela: `Scan`, `GetItem`, `PutItem`, `DeleteItem`. Imagens: ler, gravar e excluir objetos. |
| `order-api` | Tabela: `Scan`, `GetItem`, `PutItem`. Fila: `SendMessage`. |
| `order-processor` | Tabela: `GetItem`, `PutItem`, `UpdateItem`. Fila: receber, excluir, ler atributos e mudar a visibilidade. |

As três também gravam logs no próprio log group e traces no X-Ray.

### State

| Stack | State |
| --- | --- |
| 00 | Local |
| 01 | `residencia-foundation/01-frontend-stack.tfstate` |
| 02 | `residencia-foundation/02-backend-stack.tfstate`, criptografado e com lockfile |

As stacks 01 e 02 usam o bucket `residencia-state-bucket`, criado pela 00. A stack 02 não lê o state das outras: a origem do frontend é uma variável.

### Riscos conhecidos

Registrados para conhecimento. Nenhum será corrigido por este ADR.

- **Pedido sem mensagem:** a `order-api` grava o pedido antes de publicar na fila. Se a publicação falhar, o comprador recebe 500 e o pedido fica `pending`. Ele não chega à DLQ, e o aviso da parte B não o detecta.
- **Falha sem estado final:** se o estoque acabar entre o pedido e o processamento, ou se o produto for excluído, as 3 tentativas falham. O código não tem um status de erro ou cancelamento.
- **Listagens incompletas:** os `Scan` não tratam paginação. Acima de 1 MB lido, produtos ou pedidos podem sumir das listas.
- **Edição de produto sobrescreve estoque:** o `PUT` regrava o item inteiro, sem condição. Um pedido processado ao mesmo tempo pode ter sua baixa perdida.
- **Pacotes locais:** os zips não são versionados e o Terraform usa o hash deles. Recriá-los pode fazer o plano atualizar as três Lambdas.

---

## Parte B: aviso de mensagens na DLQ (não implementada)

### Opções

| Opção | Vantagem | Desvantagem |
| --- | --- | --- |
| 1. Não fazer nada | Sem custo nem permissão nova. | A falha só aparece se alguém olhar a fila. A mensagem expira em até 14 dias. |
| 2. Alarme sem ação | Um recurso. | Não avisa: alguém precisa abrir o console. |
| **3. Alarme com e-mail via SNS** | Avisa uma pessoa. Três recursos, sem código. | Exige permissões novas e confirmação manual do e-mail, que fica gravado no state. |

### Decisão proposta

Adotar a **opção 3**, a mais simples que atende ao requisito 6.

| Mudança | Arquivo |
| --- | --- |
| `aws_cloudwatch_metric_alarm`, nome `residencia-f06-order-events-dlq-not-empty` | `cloudwatch.alarms.tf` (novo) |
| `aws_sns_topic`, nome `residencia-f06-alerts` | `sns.alerts.tf` (novo) |
| `aws_sns_topic_subscription`, protocolo `email` | `sns.alerts.tf` |
| Variável `alert_email`, `sensitive` e sem valor padrão | `variables.tf` |
| Permissões descritas abaixo | `infrastructure/terraform/access/backend-permissions-policy.json` |

Configuração do alarme:

- **Métrica:** `ApproximateNumberOfMessagesVisible`, namespace `AWS/SQS`, dimensão `QueueName` da DLQ. Não usar `NumberOfMessagesSent`, que não conta mensagens movidas pelo redrive.
- **Regra:** `Maximum` maior que 0 em um período de 60 segundos.
- **Sem dados:** `ignore`, que mantém o estado atual. O SQS pode parar de enviar métricas de filas inativas, e isso não deve parecer uma recuperação.
- **Ação:** publicar no tópico ao entrar em `ALARM`. Sem aviso de retorno a `OK`.

O tópico fica sem criptografia KMS. Com a chave gerenciada `alias/aws/sns`, o CloudWatch não consegue publicar. O aviso leva dados do alarme, não o conteúdo do pedido.

O e-mail fica em um `terraform.tfvars` local, já ignorado pelo Git. `sensitive` só o oculta na saída: ele continua em texto claro no state e no arquivo de plano.

### Fluxo do aviso

1. A mensagem entra na DLQ.
2. O alarme passa para `ALARM` e publica no tópico.
3. O SNS envia o e-mail ao endereço confirmado.
4. A pessoa segue a seção "Recuperação de falhas".

### Permissões necessárias

A role de provisionamento não tem ações `cloudwatch:*` nem `sns:*` e não pode alterar o próprio acesso. O engenheiro propõe a mudança no JSON, e **o administrador a aplica antes do plano**. As roles das Lambdas e a boundary não mudam.

| Ações | ARN |
| --- | --- |
| `cloudwatch:PutMetricAlarm`, `DeleteAlarms`, `ListTagsForResource` | `arn:aws:cloudwatch:us-east-1:043309356024:alarm:residencia-f06-*` |
| `cloudwatch:DescribeAlarms` (leitura) | `arn:aws:cloudwatch:us-east-1:043309356024:alarm:*` |
| `sns:CreateTopic`, `GetTopicAttributes`, `SetTopicAttributes`, `DeleteTopic`, `ListTagsForResource`, `Subscribe` | `arn:aws:sns:us-east-1:043309356024:residencia-f06-*` |
| `sns:GetSubscriptionAttributes`, `Unsubscribe` | `arn:aws:sns:us-east-1:043309356024:residencia-f06-*` |

`DescribeAlarms` precisa de `alarm:*`: a AWS avaliou esse recurso no teste de 17/12/2026, mesmo com filtro por prefixo. As ações do SNS aceitam o ARN do tópico, segundo a referência de autorização da AWS.

**Hipótese:** esta é a lista mínima. Se houver `AccessDenied`, amplie só a ação citada no erro, com novo ajuste do administrador.

### State

Os três recursos entram no state da stack 02. Não há state novo nem migração.

### Riscos operacionais

- **Um e-mail por episódio:** o alarme só avisa ao mudar de estado. Com a DLQ já ocupada, novas falhas não geram outro e-mail. Por isso, ela deve ser esvaziada após cada investigação.
- **Assinatura não confirmada:** o `apply` termina com sucesso, mas nenhum e-mail chega até alguém clicar no link.
- **Atraso:** as 3 tentativas levam cerca de 5 minutos. A métrica de uma fila inativa pode levar mais alguns minutos para voltar.
- **Dados pessoais:** a mensagem do pedido contém nome e e-mail do comprador. Não copie seu conteúdo para chamados, logs ou evidências.
- **Custo:** um alarme e poucos e-mails. Espera-se valor próximo de zero; confirme na tabela de preços.

---

## Critérios de aceite

### Já atendidos (parte A)

Resultados informados ao arquiteto, que não os repetiu.

| Critério | Evidência |
| --- | --- |
| Rotas protegidas | 16/12/2026: 7 rotas sem token responderam 401. |
| CORS | 16/12/2026: 4 `OPTIONS` responderam 200. |
| Fluxo completo | 16/12/2026: cadastro, login, produto com imagem e pedido funcionaram. O pedido virou `processed` e o estoque baixou. |
| Observabilidade | 16/12/2026: trace no X-Ray e DLQ vazia. 17/12/2026: retenção de 30 dias aplicada. |
| Código igual à AWS | `terraform plan` mostra `No changes`. |

O caminho de falha até a DLQ **nunca foi testado**. O critério B5 cobre essa lacuna.

### Pendentes (parte B)

| # | Critério | Comando ou evidência |
| --- | --- | --- |
| B1 | Permissões aplicadas pelo administrador | `aws cloudwatch describe-alarms --alarm-name-prefix residencia-f06- --profile residencia-terraform-backend` responde sem `AccessDenied`. |
| B2 | Código válido | `terraform fmt -check` e `terraform validate` sem erros. |
| B3 | Diff pequeno | O plano mostra `3 to add, 0 to change, 0 to destroy`. Se alguma Lambda mudar, pare e confira os zips. |
| B4 | E-mail confirmado | A assinatura aparece como `Confirmed` no console do SNS. |
| B5 | Falha gera aviso | Após o teste abaixo, o alarme entra em `ALARM` e o e-mail chega em até 30 minutos. |
| B6 | Retorno ao normal | Após excluir a mensagem de teste, o alarme volta a `OK`. |
| B7 | Sem diferença pendente | `terraform plan -detailed-exitcode` retorna 0. |

**Teste do B5:** envie `{}` para a fila principal `residencia-f06-order-events`. O `order-processor` a rejeita por falta de `orderId`, sem tocar em pedidos ou estoque. Depois, exclua da DLQ só essa mensagem. Não use `purge-queue`, que apagaria também pedidos reais.

A role de provisionamento não pode enviar, ler nem excluir mensagens. O teste precisa de outra identidade, escolhida pelo residente.

## Recuperação de falhas

### Mensagem na DLQ

1. Procure `order-processing-failed` nos logs de `/aws/lambda/residencia-f06-order-processor`. O registro traz o `messageId` e o motivo.
2. Corrija a causa e escolha a ação:

| Causa | Ação |
| --- | --- |
| Falha temporária ou de permissão, já corrigida | Devolver a mensagem à fila principal (redrive). Repetir é seguro. |
| Estoque insuficiente | Repor o estoque e fazer o redrive. Sem reposição, a falha se repete. |
| Produto excluído | Não fazer redrive. O residente decide o destino do pedido, que continua `pending`. |
| Mensagem inválida | Excluir só essa mensagem. |

3. Confirme que a DLQ está vazia e que o alarme voltou a `OK`.

O redrive e a exclusão exigem uma identidade com acesso às mensagens.

### Falha no deploy

- **`apply` interrompido:** não edite o state. Corrija a causa, gere um novo plano e revise-o.
- **Lock preso:** confirme que não há outra execução antes de usar `terraform force-unlock`.
- **Desfazer a parte B:** reverta o commit e revise um plano com só 3 exclusões. Pedidos e filas não são afetados. Remova as permissões depois.
- **State danificado:** o bucket é versionado, mas a role de provisionamento não lê versões antigas. A restauração cabe ao administrador.
- **Dados da tabela:** o PITR restaura em uma tabela nova. Voltar a usá-la exige um plano próprio.

## Hipóteses a confirmar

1. As ações e os ARNs da parte B bastam (plano e `apply`).
2. A policy padrão do tópico permite que um alarme da mesma conta publique (B5).
3. Com `ignore`, o alarme volta a `OK` depois que a DLQ é esvaziada (B6).
4. Os zips locais são os mesmos do último `apply` (B3).

## Perguntas para o residente

1. A opção 3 está aprovada?
2. Qual endereço receberá os avisos? Informe-o só no `terraform.tfvars` local.
3. É aceitável que esse e-mail fique no state? Se não for, a assinatura precisa ser criada fora do Terraform, como exceção à regra de recursos.
4. Quem aplicará as permissões e qual identidade fará o teste e o redrive?
5. Um e-mail por episódio é suficiente?
6. Os riscos da parte A devem virar tarefas separadas?
