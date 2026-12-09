# tv-nightshift

Espelha o Night Shift do macOS nas telas externas (TV Samsung via HDMI), aplicando um filtro de cor quente na saída de vídeo do Mac.

- Liga/desliga junto com o Night Shift (Central de Controle ou Ajustes → Telas → Night Shift), inclusive no agendamento.
- Segue o slider de intensidade: 0 = 6500K, máximo ≈ 2700K.
- Reaplica após reconectar o cabo, a cada 2 s.

## Comandos
    ./install.sh               # compila e instala o LaunchAgent (sobe no login)
    ./uninstall.sh             # remove
    tv-nightshift status       # estado do Night Shift e da TV
    tv-nightshift on|off       # liga/desliga o Night Shift do sistema
    tail -f /tmp/tv-nightshift.log

Limitação: só afeta o que o Mac exibe na TV. Apps da própria TV (Netflix da TV etc.) não mudam.
