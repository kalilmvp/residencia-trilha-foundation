# Rollback pelo artefato original — como comprovar os bytes

Este documento explica como os workflows de rollback do frontend e do backend comprovam que **os mesmos bytes de uma release aprovada voltaram ao ar**.

## Por que não recompilar

Recompilar um commit antigo pode gerar um pacote diferente do que foi testado:

- dependências resolvidas de outra forma pelo `npm ci` (pacotes republicados ou removidos do registry);
- versão de Node/.NET diferente no runner;
- imagem do runner diferente (`ubuntu-latest` mudou de 24.04 para 26.04);
- Repository Variables (`VITE_API_URL`, IDs do Cognito…) embutidas no bundle no momento do build.

Por isso o rollback **republica o artefato guardado do run original**, sem checkout e sem build. Os artefatos ficam disponíveis por 90 dias (`retention-days: 90`).

## Visão geral

| | Backend (Lambdas) | Frontend (S3 + CloudFront) |
|---|---|---|
| Workflow de rollback | `.github/workflows/backend-rollback.yml` | `.github/workflows/frontend-rollback.yml` |
| O que identifica a release | `manifest.json`: SHA do commit + SHA-256 de cada ZIP | `release.json`: SHA do commit + run ID |
| Quem calcula o hash no ar | **AWS** (`CodeSha256` de cada Lambda) | ninguém: só o `release.json` publicado é lido |
| Nível da prova | **byte a byte** | **identidade da versão** (rótulo) |
| Cache | não há; cada invocação nova usa o código atualizado | invalidação `/*` no CloudFront |
| Evidência | tabela antes/depois/manifesto no Summary do run | tabela antes/depois do `release.json` no Summary do run |

Nos dois casos o rollback é manual (`workflow_dispatch`), protegido pelo environment `prod` (aprovação obrigatória, somente `main`) e usa o mesmo grupo de concorrência do deploy normal.

## Backend: prova byte a byte

A prova funciona porque **duas partes independentes calculam o mesmo hash**:

1. **O GitHub, no build**: calcula o SHA-256 de cada ZIP e grava no `manifest.json` do artefato.
2. **A AWS, no upload**: calcula o `CodeSha256` sobre os bytes que realmente recebeu.

Se os dois forem iguais, a Lambda está executando exatamente os bytes testados e aprovados.

```mermaid
flowchart TD
    subgraph Build["Deploy normal: workflow Backend"]
        B1[package.sh gera catalog.zip, orders.zip, processor.zip]
        B2["prepare-release.mjs grava manifest.json<br/>sha do commit + SHA-256 de cada ZIP"]
        B3[(Artefato 'backend' no GitHub)]
        B1 --> B2 --> B3
    end
    subgraph Rollback["Workflow Backend Rollback"]
        R1["① API do GitHub: run é de backend.yml,<br/>da main, success, SHA esperado?"]
        R2["② Baixa o artefato DESSE run (sem rebuild)"]
        R3["③ manifest.sha = SHA esperado?<br/>SHA-256 de cada ZIP = manifest?"]
        R4["Evidência antes: CodeSha256 atual de cada Lambda"]
        R5["④ update-function-code para cada Lambda + espera"]
        R6{"⑤ CodeSha256 calculado pela AWS<br/>= hash do manifest?"}
        R1 --> R2 --> R3 --> R4 --> R5 --> R6
    end
    B3 --> R2
    R6 -- sim --> OK["Mesmos bytes no ar ✓<br/>tabela antes/depois no Summary"]
    R6 -- não --> FAIL[Step falha com erro]
```

| Etapa | Step no YAML | O que comprova |
|---|---|---|
| ① | `Validar entradas e run de origem` | O run é uma release real, aprovada, da `main`, com o SHA informado (dados vindos da API do GitHub) |
| ② | `Baixar artefato original` (`run-id: inputs.run_id`) | Os ZIPs são os bytes originais; artefatos são imutáveis |
| ③ | `Validar manifesto e hashes do artefato` | O manifesto é do commit esperado e os ZIPs não foram alterados |
| — | `Evidência - versão antes` | Registra o `CodeSha256` de cada Lambda antes da mudança |
| ④ | `Republicar pacotes nas Lambdas` | Publica cada ZIP e espera a atualização terminar |
| ⑤ | `Evidência - versão depois` | Compara o `CodeSha256` da AWS com o manifesto; falha se algum for diferente |

**Limites:**

- O rollback restaura **código**, não o schema do banco. Mudanças de schema precisam ser retrocompatíveis.
- As três Lambdas são atualizadas uma de cada vez, então por alguns segundos podem rodar versões diferentes.

## Frontend: prova por cadeia de evidências

No frontend nenhuma verificação isolada prova "mesmos bytes". A prova é uma **cadeia**, em que cada elo se apoia no anterior:

```mermaid
flowchart TD
    subgraph Build["Deploy normal: workflow Frontend"]
        F1[npm run build gera dist/]
        F2["Registrar versão: dist/release.json<br/>{sha, run}"]
        F3[(Artefato 'frontend' no GitHub)]
        F1 --> F2 --> F3
    end
    subgraph Rollback["Workflow Frontend Rollback"]
        R1["① API do GitHub: run é de frontend.yml,<br/>da main, success, SHA esperado?"]
        R2["② Baixa o artefato DESSE run (sem rebuild)"]
        R3["③ release.json do artefato = SHA e run informados?<br/>+ imprime SHA-256 de cada arquivo no log"]
        R4["Evidência antes: release.json servido no site"]
        R5["④ s3 sync + invalidação do CloudFront"]
        R6{"⑤ release.json servido no site<br/>= SHA esperado?"}
        R1 --> R2 --> R3 --> R4 --> R5 --> R6
    end
    F3 --> R2
    R6 -- sim --> OK["Versão certa no ar ✓<br/>tabela antes/depois no Summary"]
    R6 -- não --> FAIL[Step falha com erro]
```

| Etapa | Step no YAML | O que comprova |
|---|---|---|
| ① | `Validar entradas e run de origem` | O run é uma release real, aprovada, da `main`, com o SHA informado |
| ② | `Baixar artefato original` (`run-id: inputs.run_id`) | Os arquivos são os bytes originais; artefatos são imutáveis |
| ③ | `Validar SHA do artefato` | O `release.json` dentro do artefato corresponde ao SHA e ao run; os SHA-256 de todos os arquivos ficam no log como **registro de auditoria** |
| — | `Evidência - versão antes` | Registra qual versão estava no ar |
| ④ | `Republicar artefato no S3` e `Invalidar cache do CloudFront` | Publica os arquivos e limpa o cache |
| ⑤ | `Evidência - versão depois` | Lê o `release.json` do site e falha se o SHA não for o esperado |

### A lacuna

- As etapas ① a ③ provam que **a caixa certa foi aberta**.
- A etapa ⑤ prova que **o rótulo certo está no ar**.
- **Nada compara cada arquivo publicado com o artefato.** Confia-se que o `aws s3 sync` copiou corretamente.

O `release.json` identifica a versão, mas **não é um hash do conteúdo**: se um arquivo JS estivesse diferente, o rótulo continuaria correto. Os SHA-256 impressos no log **não são comparados** com nada; servem para consulta posterior.

### Comparação com o backend

```
Backend:   ZIP ──SHA-256 no build──────────► manifest.json ─┐
           ZIP ──AWS calcula ao receber────► CodeSha256 ────┴─► iguais? ✓ mesmos bytes (prova da AWS)

Frontend:  release.json no artefato ───────────────────────┐
           release.json servido no site ───────────────────┴─► iguais? ✓ mesmo rótulo (arquivos presumidos)
```

**Analogia:** o backend pesa cada pacote na chegada e compara com a nota fiscal. O frontend confere o número do pedido na porta e confia que o caminhão não trocou nenhuma caixa.

## Como fechar a lacuna no frontend (não implementado)

Custo de cada opção, da mais barata para a mais completa:

| Opção | Como funciona | Custo | Ressalvas |
|---|---|---|---|
| **ETag do S3** | Um `ListObjectsV2` retorna até 1.000 objetos com o ETag, que é o **MD5** calculado pelo S3. Compara-se com o MD5 local de cada arquivo do artefato. | Quase zero: 10.000 arquivos = 10 chamadas, sem download | Arquivos acima de ~8 MB são enviados em partes (ETag termina em `-N`); buckets com KMS não retornam MD5 |
| **Download pelo CloudFront** | Baixa cada arquivo pelo site e compara o SHA-256 com o do artefato | Proporcional ao **tamanho** do site, não à quantidade de arquivos; pode ser paralelo | Prova o que o **usuário** recebe, incluindo a CDN |
| **Nomes com hash do Vite** | Assets têm o conteúdo no nome (`index-BxK3f.js`). Basta conferir os bytes do `index.html` e que os assets referenciados existem | Um download | Evidência forte, mas não absoluta: alguém poderia sobrescrever um asset mantendo o nome |

Neste projeto o `dist/` tem 3 arquivos e cerca de 350 KB, então o download pelo CloudFront custaria uma fração de segundo. Para sites grandes, o ETag é a opção mais barata, e o download só do `index.html` complementa a prova do que a CDN entrega.

## Resposta: como comprovar que os mesmos bytes voltaram ao ar?

> **Backend (Lambdas):** o build registra no `manifest.json` o SHA do commit e o SHA-256 de cada ZIP, e esse manifesto fica no artefato do run original. O rollback baixa esse artefato (sem rebuild), confere que os ZIPs batem com o manifesto e, após publicar, compara o `CodeSha256` de cada Lambda — calculado pela própria AWS sobre os bytes recebidos — com o manifesto. Se forem iguais, os mesmos bytes da release aprovada estão no ar. A tabela antes/depois no Summary do run é a evidência.
>
> **Frontend:** o rollback valida pela API do GitHub que o run de origem é do workflow Frontend, da `main`, concluído com sucesso e com o SHA esperado. Depois baixa o artefato desse run (sem rebuild), confere que o `release.json` do artefato corresponde ao SHA e ao run informados e imprime no log o SHA-256 de todos os arquivos, como registro de auditoria. Após publicar e invalidar o CloudFront, o `release.json` servido no site mostra o SHA da release restaurada. O `release.json` identifica a versão, mas não é um hash do conteúdo; uma prova byte a byte exigiria comparar os arquivos publicados com os hashes do artefato.
