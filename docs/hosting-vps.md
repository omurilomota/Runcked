# Hospedando uma partida (VPS)

Uma instância do servidor dedicado = uma sala privada. Você aluga uma VPS Linux barata (1 vCPU e 512 MB–1 GB já bastam), roda o servidor em modo headless e compartilha o endereço e a senha com os amigos. O servidor é a autoridade: ele valida movimentos, itens, portas, capturas, o vigia e a vitória.

## 1) Envie o servidor para a VPS

Baixe o binário Linux do servidor na release (**v0.5.0** → `fuga-server-linux.zip`, que contém `fuga-server.x86_64`) ou gere no seu computador:

```bash
godot --headless --path . --export-release "Linux Server" build/fuga-server-linux/fuga-server.x86_64
```

Copie para a VPS:

```bash
ssh usuario@IP_DA_VPS 'sudo mkdir -p /opt/fuga'
scp -r build/fuga-server-linux/* usuario@IP_DA_VPS:/opt/fuga/
scp -r deploy/* usuario@IP_DA_VPS:/opt/fuga/
```

Instale a pasta `deploy/` junto (`deploy/fuga.env.example`, `deploy/fuga-server.service`, `deploy/Caddyfile.example`, `deploy/start-server.sh`).

Na VPS:

```bash
chmod +x /opt/fuga/fuga-server.x86_64 /opt/fuga/start-server.sh
```

> O binário é auto-contido (o `.pck` está embutido) e não precisa do Godot instalado na VPS.

## 2) Configure porta, bind e senha

Crie `/opt/fuga/fuga.env` (baseado em `deploy/fuga.env.example`):

```bash
FUGA_PORT=9000
FUGA_BIND=127.0.0.1
FUGA_PASSWORD=troque-por-uma-senha-forte
FUGA_AUTOSTART=0
```

- `FUGA_PASSWORD_FILE` também é aceito (arquivo com `chmod 600`) — nunca coloque a senha no Git.
- `FUGA_BIND=127.0.0.1` deixa o Godot acessível só localmente, atrás do Caddy; use `0.0.0.0` apenas se não houver proxy (ex.: testes na rede local).
- `FUGA_AUTOSTART=1` inicia uma partida só-bots imediatamente e reinicia partidas sozinho.
- `FUGA_START_DELAY` (segundos, padrão 8) é a espera após o primeiro humano entrar quando `FUGA_AUTOSTART=1`.

```bash
chmod 600 /opt/fuga/fuga.env
```

## 3) Inicie o servidor em modo headless

Manual (para testar):

```bash
set -a; . /opt/fuga/fuga.env; set +a
/opt/fuga/fuga-server.x86_64 --headless -- --server
```

Ou use o script:

```bash
/opt/fuga/start-server.sh
```

O servidor escreve logs no stdout/stderr sem nunca imprimir a senha.

## 4) Mantenha rodando e veja os logs

Use o `deploy/fuga-server.service` (revise os caminhos e o usuário se necessário):

```bash
sudo cp /opt/fuga/fuga-server.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now fuga-server
```

```bash
sudo journalctl -u fuga-server -f     # logs
sudo systemctl restart fuga-server    # reiniciar
```

Para atualizar: substitua o binário e rode `sudo systemctl restart fuga-server`.

## 5) Firewall e WSS com Caddy (para navegadores)

Páginas HTTPS só podem abrir conexões `wss://`. Aponte um subdomínio para o IP da VPS (registro A/AAAA), libere as portas 80 e 443 (TCP e UDP) no firewall e rode o Caddy com `deploy/Caddyfile.example`:

```
jogo.seudominio.com {
    reverse_proxy 127.0.0.1:9000
}
```

O Caddy emite e renova o certificado sozinho e encaminha o WebSocket para o servidor Godot. Não exponha a porta 9000 na internet quando usar o proxy. Não desative a validação de certificados.

## 6) Conecte os amigos pelo navegador

Cada amigo abre o jogo no navegador, entra em **Jogar com amigos**, informa `wss://jogo.seudominio.com`, a senha e o nome, e clica em **Entrar na partida**. O primeiro a entrar vira anfitrião e pode iniciar a partida (**Iniciar partida** aparece na sala de espera); vagas vazias são preenchidas por bots. Quem cair durante a partida é substituído por um bot.

Sem domínio (teste local/rede): use `ws://IP:9000` a partir de uma página HTTP (ex.: abrindo o jogo desktop ou servindo a build web localmente) e libere a porta 9000.

## Solução de problemas

- **Não conecta**: verifique se o serviço está ativo (`systemctl status fuga-server`), se a porta está liberada (`ss -ltnp | grep 9000`) e se o `FUGA_BIND` corresponde ao uso (127.0.0.1 atrás do proxy, 0.0.0.0 sem proxy).
- **Senha incorreta**: confira `FUGA_PASSWORD`/`FUGA_PASSWORD_FILE` e reinicie o serviço.
- **Sala cheia**: o limite é de 4 jogadores humanos; as demais vagas são bots.
- **Partida em andamento**: só é possível entrar entre partidas; aguarde a próxima ou reinicie o serviço.
- **Certificado/CORS no navegador**: use `wss://` em páginas HTTPS e mantenha o proxy Caddy na frente do servidor Godot.

## Segurança

- Nunca commite `fuga.env` nem o arquivo de senha.
- Use senha forte e, de preferência, `FUGA_PASSWORD_FILE` com `chmod 600`.
- Mantenha o Godot atrás do proxy (127.0.0.1), abrindo na internet apenas 80/443.
- O servidor limita tentativas de autenticação e descarta conexões que não autenticam em 12 s.
