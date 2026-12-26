### Prove da consegnare

Quando cambia il comportamento, il rapporto finale contiene le voci che si applicano:

- **Test rosso**: comando e riga di errore del test fallito prima dell'implementazione. Se i test sono nati dopo, dichiaralo e rompi il codice di proposito per mostrare che falliscono: è un ripiego, non TDD.
- **Fonte dei fatti sul framework** (default, convenzioni, semantica di sicurezza): sonda eseguita, file, URL oppure «memoria». Se decide il comportamento, «memoria» non basta: verifica con codice eseguibile.
- **Misura**, per i lavori di velocità: prima e dopo su dati realistici, più quanto lavoro si evita davvero (es. elementi riusati), non solo il tempo.
- **«Non raggiungibile»** o **«instabile»**: l'output che lo dimostra.
- **Non verificato**: ciò che resta da provare.

### Casi limite

Un test per ogni voce che si applica:

- riferimenti ciclici o verso sé stessi;
- omonimi in moduli diversi, overload con lo stesso numero di argomenti, tipi esterni non risolti: l'ambiguità si dichiara, non si indovina;
- un record danneggiato fra molti sani, per ogni lettura in elenco;
- scrittura o cancellazione interrotta a metà; dati eliminati che restano in indici o cache;
- funzione condivisa modificata: un test per ogni chiamante;
- comportamento legato al tempo: verifica la proprietà, non il cronometro.
