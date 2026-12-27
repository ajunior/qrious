# QRious

O QRious lê QR codes que já estão na sua tela: um link numa página, um código
de verificação em duas etapas, uma rede Wi-Fi num slide. Não precisa pegar o
celular.

## Lendo

- **Ler a Tela** (ou **Espaço**) lê a tela inteira. A janela do QRious some
  por um instante para não cobrir nada.
- **Selecionar Região** (ou **Shift+Espaço**) congela a tela e deixa você
  arrastar uma caixa em volta de um código. Pressione **Esc** ou clique em
  **Cancelar** para desistir.

Quando acha um código, o cartão dele abre na hora. Quando acha vários, o
QRious mostra a tela com cada código numerado: clique em um ou escolha na
lista abaixo.

Você também pode abrir uma imagem com o QRious: `qrious imagem.png`.

## Entendendo o resultado

O cartão mostra o que o código contém:

- **Link**: o endereço e o site para onde ele leva. Um aviso aparece quando o
  endereço esconde um nome de usuário antes do site ou usa caracteres
  parecidos com outros (punycode). Links nunca são abertos automaticamente:
  clique em **Abrir no Navegador** quando tiver certeza.
- **OTP · 2FA**: o serviço, a conta e a chave secreta, oculta até você clicar
  em **Mostrar**. Copie a chave ou o endereço `otpauth://` inteiro para o seu
  app autenticador.
- **Wi-Fi**: o nome da rede, a segurança e a senha, oculta até você clicar em
  **Mostrar**.
- **E-mail** e **Contato**: o endereço, o assunto, o telefone ou a
  organização.
- **Texto**: qualquer outra coisa, do jeito que está.

**Bruto** mostra o texto exato do código.

## Atalhos

| Atalho | Ação |
|---|---|
| Espaço | Ler a tela inteira |
| Shift+Espaço | Selecionar uma região da tela |
| Esc | Cancelar a seleção de região |
| F1 | Abrir esta página de ajuda |

## Privacidade

O QRious não salva nada no disco. Os códigos lidos ficam em **Recentes nesta
sessão** só enquanto a janela está aberta; **Limpar** apaga na hora. A imagem
da tela fica na memória só o tempo de ser lida.

No Freesbee, o QRious captura a tela com o `grim` (`pkg install grim`).
