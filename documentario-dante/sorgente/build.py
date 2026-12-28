"""Genera il dossier PDF. Uso: npm i && python3 build.py  (serve Playwright per Node con Chromium)."""
import re, math, subprocess, pathlib, json
from pypdf import PdfReader, PdfWriter
from copione import CAPITOLI
QUI=pathlib.Path(__file__).parent.resolve()
OUT=QUI.parent/"Il_pane_altrui_dossier_documentario_Dante.pdf"
plain=lambda s:re.sub('<[^>]+>',' ',s)
wc=lambda s:len(plain(s).split())
DUR=sum(c[3] for c in CAPITOLI)
VO=sum(wc(r[2]) for c in CAPITOLI for r in c[4] if r[0]=='VO')
NINT=sum(r[0]=='INT' for c in CAPITOLI for r in c[4])
NLET=sum(r[0]=='LET' for c in CAPITOLI for r in c[4])
eur=lambda n:f"{n:,.0f}".replace(",",".")+" €"

FACES="".join(f"@font-face{{font-family:'{n}';font-weight:{w};font-style:{s};src:url('node_modules/@fontsource/{p}/files/{p}-{sub}-{w}-{s}.woff2');unicode-range:{ur}}}"
  for n,p in (("Alegreya","alegreya"),("Alegreya Sans","alegreya-sans")) for w in (400,500,700) for s in ("normal","italic")
  for sub,ur in (("latin","U+0000-00FF,U+2000-206F,U+20AC,U+2212"),("latin-ext","U+0100-02BA")))

CSS=FACES+"""
:root{--blu:#1d3a78;--rosso:#b3261e;--ink:#1b1d24;--mid:#5b6070;--line:#cfd4e0;--tint:#eef1f8}
@page{size:A4;margin:22mm 20mm 22mm 20mm;@bottom-left{content:"Il pane altrui · dossier di produzione";font:400 8.5pt 'Alegreya Sans';color:#5b6070}@bottom-right{content:counter(page);font:500 9.5pt 'Alegreya Sans';color:#1d3a78}}
@page cover{margin:0;@bottom-left{content:none}@bottom-right{content:none}}
*{box-sizing:border-box}html{-webkit-print-color-adjust:exact}
body{margin:0;font:400 11pt/1.45 'Alegreya';color:var(--ink)}
p{margin:0 0 3mm;orphans:3;widows:3;text-wrap:pretty}
h1{font:700 25pt/1.1 'Alegreya';color:var(--blu);margin:0 0 5mm;text-wrap:balance}
h2{font:700 14pt/1.25 'Alegreya';color:var(--ink);margin:7mm 0 2mm;break-after:avoid}
section{break-before:page}
.lead{font-size:13.5pt;line-height:1.4;margin-bottom:5mm}
a{color:inherit}
table{width:100%;border-collapse:collapse;font:400 9.8pt/1.35 'Alegreya Sans';font-variant-numeric:lining-nums;margin:2mm 0 5mm}
th{font-weight:700;text-align:left;color:var(--blu);border-bottom:1.2pt solid var(--blu);padding:1.6mm 3mm 1.6mm 0;vertical-align:bottom}
td{border-bottom:.5pt solid var(--line);padding:1.8mm 3mm 1.8mm 0;vertical-align:top}
tr{break-inside:avoid}thead{display:table-header-group}
td:last-child,th:last-child{padding-right:0}
.n{text-align:right;font-variant-numeric:lining-nums tabular-nums;white-space:nowrap}
.n:not(:last-child){padding-right:8mm}
tr.tot td{font-weight:700;border-bottom:0;border-top:1.2pt solid var(--blu)}
td b,li b{font-weight:700}
ul,ol{margin:0 0 4mm;padding-left:5.5mm}li{margin-bottom:1.4mm;break-inside:avoid}
.box{background:var(--tint);padding:4mm 5mm;margin:4mm 0;break-inside:avoid;font:400 10pt/1.4 'Alegreya Sans'}
.box b:first-child{color:var(--blu)}.box p:last-child{margin:0}
.warn{background:#fbeceb}.warn b:first-child{color:var(--rosso)}
.small{font:400 9.3pt/1.4 'Alegreya Sans';color:var(--mid)}
/* copertina */
.cover{page:cover;width:210mm;height:297mm;background:var(--blu);color:#fff;position:relative;overflow:hidden;break-before:auto}
.cover svg{position:absolute;inset:0}
.cover .t{position:absolute;left:20mm;top:24mm}
.cover h1{color:#fff;font-size:62pt;line-height:.95;margin:0 0 6mm}
.cover .s{font:400 17pt/1.35 'Alegreya'}
.cover .f{position:absolute;left:20mm;bottom:18mm;font:400 11pt/1.45 'Alegreya Sans'}
/* indice */
.toc{list-style:none;padding:0;margin:0}.toc li{display:flex;align-items:baseline;gap:2mm;padding:2.1mm 0;border-bottom:.5pt solid var(--line);margin:0;font-size:12pt}
.toc li span:last-child{margin-left:auto;font:500 11pt 'Alegreya Sans';color:var(--blu)}.toc .sub{padding-left:7mm;font-size:10.8pt;color:var(--mid)}
/* copione */
.cap{display:flex;justify-content:space-between;align-items:flex-end;margin-bottom:3mm;gap:8mm}
.cap h1{margin:0}.cap .k{font:500 11pt/1.3 'Alegreya Sans';color:var(--rosso);margin-bottom:1mm}
.cap .d{font:400 10pt/1.35 'Alegreya Sans';color:var(--mid);text-align:right;white-space:nowrap}
table.av{font:inherit;margin:0 0 1mm}.av+.box{margin:2mm 0 0;padding:3mm 5mm}
.av td{border-bottom:0;padding:1.45mm 0}
.av td:first-child{width:34%;padding-right:7mm;font:400 9.5pt/1.38 'Alegreya Sans';color:var(--mid)}
.av td:last-child{font:400 10.9pt/1.39 'Alegreya'}
.av .w{font:700 9pt/1.3 'Alegreya Sans';margin-bottom:.6mm;display:block}
.VO .w{color:var(--blu)}.LET .w{color:var(--rosso)}.INT .w,.SIL .w{color:var(--mid)}
.av tr.LET td:last-child{font-style:italic;font-size:12.4pt;color:var(--rosso);padding:3mm 0}
.av tr.LET cite{display:block;font:400 9pt 'Alegreya Sans';color:var(--mid);margin-top:1mm}
.av tr.INT .q{background:var(--tint);padding:3mm 4mm;font:400 10.5pt/1.4 'Alegreya Sans'}
.bar{display:flex;height:11mm;margin:3mm 0 1mm}.bar div{border-right:1.2pt solid #fff;color:#fff;font:700 9pt/11mm 'Alegreya Sans';text-align:center}
.form p{margin-bottom:4mm}.ln{display:inline-block;border-bottom:.6pt solid var(--ink)}
.check{list-style:none;padding:0}.check li{padding-left:8mm;position:relative}.check li:before{content:"";position:absolute;left:0;top:1mm;width:3.6mm;height:3.6mm;border:.9pt solid var(--blu)}
"""

def cover():
    # l'imbuto dell'Inferno: nove cerchi che si stringono, un'uscita, una stella
    g="";cx=118
    for i in range(9):
        y=128+i*13.5; rx=82-i*8.4; ry=rx*.2
        g+=f'<ellipse cx="{cx}" cy="{y:.1f}" rx="{rx:.1f}" ry="{ry:.1f}" fill="#1d3a78" stroke="#fff" stroke-opacity="{.95-i*.07:.2f}" stroke-width=".45"/>'
    y=250
    g+=f'<path d="M{cx} 238 C {cx} 250, {cx+34} 252, {cx+52} 268" fill="none" stroke="#fff" stroke-opacity=".6" stroke-width=".4" stroke-dasharray="1.2 1.4"/>'
    sx,sy=cx+55,270.5
    pts=" ".join(f"{sx+(3.6 if k%2==0 else 1.05)*math.sin(k*math.pi/8):.2f},{sy-(3.6 if k%2==0 else 1.05)*math.cos(k*math.pi/8):.2f}" for k in range(16))
    g+=f'<polygon points="{pts}" fill="#fff"/>'
    return f'''<div class="cover"><svg viewBox="0 0 210 297">{g}</svg><div class="t"><h1>Il pane<br>altrui</h1><div class="s">Dante, l’esilio, il libro.<br>Un documentario di {DUR} minuti</div></div>
<div class="f">Dossier completo: soggetto, copione,<br>luoghi, interviste, budget, bandi<br>Prima versione, dicembre 2026</div></div>'''

def copione():
    h="";start=0
    lab={"VO":"Voce narrante","LET":"Lettura","INT":"Intervista da girare","SIL":"Senza parole"}
    for k,(cap,tit,luogo,dur,righe,nota) in enumerate(CAPITOLI):
        rows=""
        for t,im,tx in righe:
            if t=="LET":
                v,c=tx.split("|"); b=f'{v}<cite>{c}</cite>'
            elif t=="INT": b=f'<div class="q"><span class="w">{lab[t]}</span>{tx}</div>'
            elif t=="SIL": b=f'<span class="w">{lab[t]}</span>'
            else: b=tx
            rows+=f'<tr class="{t}"><td>{im}</td><td>{b}</td></tr>'
        h+=f'''<section><div class="cap"><div><div class="k">{cap}</div><h1 data-toc="sub">{tit}</h1></div><div class="d">{luogo}<br>dal minuto {start} al minuto {start+dur}</div></div>
<table class="av"><tbody>{rows}</tbody></table><div class="box"><p><b>Nota storica.</b> {nota}</p></div></section>'''
        start+=dur
    return h

def barra():
    cols=["#5b6070","#1d3a78","#1d3a78","#b3261e","#1d3a78","#1d3a78","#1d3a78","#5b6070"]
    return '<div class="bar">'+"".join(f'<div style="width:{c[3]/DUR*100:.3f}%;background:{cols[i]}">{c[3]}′</div>' for i,c in enumerate(CAPITOLI))+'</div>'

def mappa():
    L=[("Firenze",43.77,11.25,"e",1),("Poppi e Campaldino",43.72,11.76,"e",2),("Castelnuovo Magra e Sarzana",44.10,10.0,"e",3),("Mulazzo",44.32,9.89,"w",3),("Verona",45.44,10.99,"n",4),("Venezia",45.44,12.34,"n",5),("Valli di Comacchio",44.63,12.17,"w",5),("Ravenna",44.42,12.20,"s",6)]
    X=lambda lo:52+(lo-9.7)*46; Y=lambda la:10+(45.55-la)*64
    order=range(8)
    path=" ".join(("M" if i==0 else "L")+f"{X(L[j][2]):.1f} {Y(L[j][1]):.1f}" for i,j in enumerate(order))
    s=f'<svg viewBox="0 0 250 138" style="width:100%;display:block;margin:2mm 0"><rect width="250" height="138" fill="#eef1f8"/><path d="{path}" fill="none" stroke="#1d3a78" stroke-width=".5" stroke-dasharray="1.6 1.4"/>'
    for n,la,lo,p,_ in L:
        x,y=X(lo),Y(la); dx,dy,a={"e":(3,1.3,"start"),"w":(-3,1.3,"end"),"n":(0,-3.2,"middle"),"s":(0,6,"middle")}[p]
        if n.startswith("Castel"): dy=-1
        if n=="Firenze": dx,dy,a=-3,1.3,"end"
        s+=f'<circle cx="{x:.1f}" cy="{y:.1f}" r="2" fill="#b3261e"/><text x="{x+dx:.1f}" y="{y+dy:.1f}" text-anchor="{a}" font-family="Alegreya Sans" font-weight="500" font-size="5.6" fill="#1b1d24">{n}</text>'
    return s+'</svg>'

BUD=[("Ricerca e sviluppo",500,4000),("Regia e scrittura",0,9000),("Organizzazione",0,7000),("Troupe, 12 giorni",2400,18000),("Camera, luci, audio",1200,6000),("Drone con pilota abilitato",400,2000),("Viaggi, vitto, alloggio",2600,8500),("Permessi e uso degli spazi",800,4000),("Archivio e riproduzioni",500,3500),("Voce narrante e lettori",600,3000),("Musica",500,5000),("Montaggio",2000,11000),("Color e mix audio",800,6000),("Grafica, mappe, titoli",500,5000),("Sottotitoli e master",400,2500),("Assicurazione e consulenza legale",500,2500)]
A=sum(b[1] for b in BUD);B=sum(b[2] for b in BUD);IA,IB=round(A*.1),round(B*.1)
def tab(head,rows,num=(),w=None):
    c=lambda i:' class="n"' if i in num else ''
    st=lambda i:f' style="width:{w[i]}"' if w else ''
    return "<table><thead><tr>"+"".join(f"<th{c(i)}{st(i)}>{x}</th>" for i,x in enumerate(head))+"</tr></thead><tbody>"+"".join("<tr>"+"".join(f"<td{c(i)}>{x}</td>" for i,x in enumerate(r))+"</tr>" for r in rows)+"</tbody></table>"
budget=tab(["Voce","Essenziale","Professionale"],[(a,eur(b) if b else "a tuo carico",eur(c)) for a,b,c in BUD]+[("Imprevisti, 10%",eur(IA),eur(IB))],(1,2),("50%","25%","25%")).replace("</tbody>",f'<tr class="tot"><td>Totale</td><td class="n">{eur(A+IA)}</td><td class="n">{eur(B+IB)}</td></tr></tbody>')

H=lambda t:f'<h1 data-toc="main">{t}</h1>'
voc=round(VO/120)
CORPO=f'''
<section>{H("Il film in una pagina")}
<p class="lead">Nel 1302 Firenze condanna a morte un politico di trentasei anni. Lui non torna più a casa e in esilio scrive la <i>Commedia</i>. La città che lo ha cacciato passerà i secoli seguenti a chiedere indietro le sue ossa.</p>
<h2>L’idea</h2>
<p>Quasi tutti i racconti su Dante partono dalla selva oscura. Questo parte da un muro: quello da cui, a Ravenna, nel 1865, salta fuori una cassetta con le sue ossa. È una scena da giallo, è documentata, e pone subito una domanda che tiene in piedi tutto il film: <b>chi nasconde un poeta morto, e perché?</b></p>
<p>La risposta è l’esilio. Dante smette di essere un uomo di potere fiorentino e diventa l’autore che conosciamo mentre vive in casa d’altri. Il titolo viene dai versi con cui lo racconta lui stesso, nel canto XVII del <i>Paradiso</i>.</p>
<h2>Perché può interessare oggi</h2>
<p>Un uomo perde la casa, il lavoro e la reputazione in poche settimane, e deve ricominciare dipendendo dagli altri. Chi guarda può non aver mai letto un verso e riconoscersi lo stesso. Per questo nel film, accanto agli studiosi, parla anche una persona che oggi vive in esilio.</p>
<h2>Scheda</h2>
{tab(["",""],[("<b>Titolo</b>","Il pane altrui (provvisorio)"),("<b>Formato</b>",f"Documentario unico, {DUR} minuti, 4K, 25 fps, italiano con sottotitoli inglesi"),("<b>Pubblico</b>","Generale, dai 14 anni. Adatto anche a scuole e festival"),("<b>Struttura</b>","Prologo, sei capitoli, epilogo"),("<b>Ingredienti</b>",f"Voce narrante, {NLET} letture, {NINT} interviste, luoghi reali, mappe animate"),("<b>Riprese</b>","12 giorni tra Toscana, Lunigiana, Veneto e Romagna"),("<b>Costo stimato</b>",f"Da circa {eur(round((A+IA)/1000)*1000)} (essenziale) a circa {eur(round((B+IB)/1000)*1000)} (professionale)")],w=("26%","74%")).replace("<thead><tr><th style=\"width:26%\"></th><th style=\"width:74%\"></th></tr></thead>",'<colgroup><col style="width:26%"><col></colgroup>')}
</section>

<section>{H("Stile e regole di regia")}
<p class="lead">Niente parrucche, niente roghi in costume. Dante non si vede mai in faccia: si vedono i luoghi dove è stato, e le persone che oggi lo leggono.</p>
<h2>Immagini</h2>
<ul><li><b>I luoghi come sono adesso.</b> Turisti, impalcature e motorini restano in campo. Il passato arriva con la voce e con il suono.</li>
<li><b>Tre motivi che ritornano:</b> muri, scale, porte. Ogni capitolo ne contiene almeno uno. Alla fine lo spettatore li riconosce da solo.</li>
<li><b>Camera ferma o in lento movimento.</b> Il drone solo per l’Appennino, Campaldino e le Valli di Comacchio.</li>
<li><b>Luce naturale</b>, alba e tardo pomeriggio. Interni con una sola fonte, dove è permesso.</li></ul>
<h2>Suono e musica</h2>
<ul><li>I suoni fanno la ricostruzione storica: zoccoli su un campo vuoto, una folla in una piazza deserta.</li>
<li>Pochi strumenti: voce sola, un organo portativo, un pianoforte. Musica composta per il film, oppure brani medievali eseguiti apposta.</li>
<li>I momenti segnati «senza parole» nel copione vanno difesi in montaggio.</li></ul>
<h2>Voce narrante</h2>
<p>Presente, frasi brevi, tono di chi racconta a tavola. Una voce non impostata: potresti essere tu. Le letture dantesche invece sono affidate a un’altra voce, così non si confondono mai.</p>
<h2>Come si divide il tempo</h2>
{tab(["Elemento","Minuti","Nota"],[("Voce narrante",voc,f"{eur(VO)[:-2]} parole a circa 120 al minuto"),("Letture",4,f"{NLET} brani"),("Interviste",21,f"{NINT} blocchi da due o tre minuti"),("Immagini, suono, silenzi, titoli",DUR-voc-25,"il respiro del film"),("<b>Totale</b>",f"<b>{DUR}</b>","")],(1,),("40%","16%","44%"))}
</section>

<section>{H("La struttura")}
<p>Il film apre con il mistero del 1865, torna indietro e procede in ordine cronologico fino a ricongiungersi con quella cassetta. Il centro emotivo è il capitolo 3, in rosso.</p>
{barra()}<p class="small">Durata in minuti dal prologo all’epilogo, {DUR} in tutto.</p>
{tab(["Parte","Che cosa succede","Domanda che lascia aperta","Min."],[
("<b>Prologo</b><br>La cassetta","Ravenna 1865: le ossa di Dante escono da un muro.","Chi le ha nascoste, e da chi?",3),
("<b>1</b><br>Il bel San Giovanni","Infanzia, Beatrice, la battaglia, la promessa di un libro.","Come diventa un nemico della sua città?",8),
("<b>2</b><br>Due mesi al potere","Priore, ambasciatore, condannato al rogo.","Che cosa fa chi non può tornare?",8),
("<b>3</b><br>Il pane altrui","Quasi vent’anni in casa d’altri, il rifiuto del perdono.","Che cosa salva un uomo così?",10),
("<b>4</b><br>Il libro","La <i>Commedia</i>: il viaggio, i personaggi, la lingua.","Farà in tempo a finirla?",10),
("<b>5</b><br>L’ultima ambasciata","Ravenna, Venezia, le febbri, la morte.","Tornerà almeno da morto?",5),
("<b>6</b><br>Le ossa","Firenze le vuole, i frati le nascondono, la guerra le seppellisce.","È finita?",5),
("<b>Epilogo</b><br>L’olio","La lampada di Ravenna e chi legge Dante oggi.","",3)],(3,),("23%","38%","30%","9%"))}
<h2>Come leggere il copione</h2>
<p>A sinistra ci sono le immagini, a destra quello che si sente. In nero la voce narrante, in rosso le letture, su fondo azzurro le interviste. Il testo delle interviste non è scritto, perché le risposte le daranno le persone: trovi la domanda principale e il punto in cui inserirla.</p>
</section>
<div id="copione"></div>

<section>{H("Le interviste")}
<p>Sette o otto persone bastano. Meglio poche voci che ritornano di una lunga fila di esperti. I nomi qui sotto sono <b>proposte da contattare</b>: nessuno è stato sentito.</p>
{tab(["Profilo","Capitolo","Da chi partire"],[
("Storico del Medioevo e biografo","1, 2","Alessandro Barbero, Giuliano Milani, Elisa Brilli: tutti autori di biografie dantesche recenti"),
("Archivista della Spezia","3","Archivio di Stato della Spezia, che conserva gli atti del 1306"),
("Persona in esilio oggi","3","Associazioni per rifugiati. Serve tempo: incontri prima, camera poi"),
("Attore o attrice","4","Chi ha portato Dante in teatro, anche in una compagnia locale"),
("Linguista","4","Accademia della Crusca, università di Firenze o Bologna"),
("Storico dell’arte o guida","5","Ravenna, per i mosaici"),
("Responsabile museale","6","Museo Dante di Ravenna, per la cassetta e la storia delle ossa")],w=("30%","14%","56%"))}
<h2>Domande per tutti</h2>
<ul><li>Quando ha incontrato Dante per la prima volta, e le era piaciuto?</li><li>Qual è l’errore che sente ripetere più spesso su di lui?</li><li>Se potesse chiedergli una cosa sola?</li><li>Mi legge un verso che sa a memoria?</li></ul>
<h2>Domande per gli storici</h2>
<ul><li>Dante era innocente? Che cosa possiamo dire con i documenti in mano?</li><li>Perché nel 1315 ha rifiutato di tornare?</li><li>Quanto era famoso quando è morto?</li></ul>
<h2>Domande per chi vive in esilio</h2>
<ul><li>Che cosa si è portato via, e che cosa ha lasciato?</li><li>C’è un sapore di casa che qui non ritrova?</li><li>Accetterebbe di tornare a condizione di dichiararsi colpevole?</li></ul>
<div class="box"><p><b>Sul set.</b> Chiedi sempre di includere la domanda nella risposta, perché la tua voce non si sentirà. Lascia tre secondi di silenzio prima di passare oltre: spesso la frase migliore arriva lì. Registra un minuto di rumore d’ambiente in ogni stanza.</p></div>
</section>

<section>{H("I luoghi")}
{mappa()}<p class="small">Posizioni in scala, senza coste né confini. La linea segue l’ordine di ripresa consigliato.</p>
{tab(["Luogo","Che cosa girare","Cap.","Giorni"],[
("<b>Firenze</b>","Battistero, Santa Margherita dei Cerchi, case-torri, Bargello, Palazzo Vecchio, cenotafio in Santa Croce","1, 2, 6",4),
("<b>Poppi e Campaldino</b>","La piana all’alba, il castello dei conti Guidi, scale e cucine","1, 3",1),
("<b>Lunigiana e La Spezia</b>","Castelnuovo Magra, Sarzana, Mulazzo, l’atto del 1306 in archivio","3",2),
("<b>Verona</b>","Piazza dei Signori, Arche Scaligere","5",1),
("<b>Venezia e Valli di Comacchio</b>","Laguna, canneti, barche, acqua ferma","5",1),
("<b>Ravenna</b>","Tomba, Quadrarco di Braccioforte, San Francesco, Museo Dante, mosaici, pineta di Classe","Prol., 5, 6, Epil.",3)],(3,),("24%","50%","15%","11%"))}
<p>Totale: 12 giorni. La consegna dell’olio avviene a settembre: se vuoi filmarla, tieni libero un giorno in più a Ravenna.</p>
<h2>Da sapere prima di partire</h2>
<ul><li>La Casa di Dante a Firenze è una ricostruzione del Novecento. Si può usare, ma va detto.</li><li>Roma è solo evocata: per il capitolo 2 basta materiale di repertorio o una giornata leggera.</li><li>Chiese, musei e aree archeologiche chiedono autorizzazioni separate, con tempi diversi. Sono la cosa da avviare per prima.</li></ul>
</section>

<section>{H("Piano di lavoro")}
<p>Dodici mesi. Se parti a gennaio 2027 le riprese cadono in primavera e a settembre, quando Firenze porta l’olio a Ravenna. Il film è pronto a inizio 2028, in tempo per il Dantedì del 25 marzo.</p>
{tab(["Mese","Fase","Che cosa deve essere pronto alla fine"],[
("1","Ricerca","Copione rivisto da uno storico, elenco degli intervistati, scelta del produttore"),
("2","Preparazione","Sopralluoghi, richieste di permesso inviate, budget definitivo"),
("3","Trailer","Il prologo: tre minuti girati a Ravenna, da allegare a bandi e lettere"),
("4–5","Riprese, primo blocco","Firenze, Casentino, Lunigiana, Verona"),
("6–8","Montaggio di prova","Primi tre capitoli montati con voce provvisoria"),
("9","Riprese, secondo blocco","Ravenna, Comacchio, Venezia, consegna dell’olio"),
("10–11","Montaggio","Versione completa, proiezione di prova con dieci persone che non sono amici"),
("12","Finalizzazione","Musica, voce definitiva, color, mix, sottotitoli, master")],w=("11%","27%","62%"))}
<h2>Una giornata tipo di riprese</h2>
{tab(["Ora","Attività"],[("5:30","Esterni all’alba, strade vuote"),("9:00","Pausa, copia dei file su due dischi"),("10:30","Intervista, con un’ora per le luci e un’ora di conversazione"),("14:00","Interni e dettagli: muri, scale, porte, mani"),("17:30","Esterni con luce bassa, ultima mezz’ora solo suoni"),("20:00","Seconda copia dei file, elenco delle inquadrature mancanti")],w=("14%","86%"))}
<h2>Troupe</h2>
<p><b>Essenziale:</b> regista che fa anche camera, un fonico, un tuttofare con patente. <b>Professionale:</b> regista, direttore della fotografia, assistente, fonico, organizzatore, montatore, grafico, musicista, consulente storico.</p>
<h2>Attrezzatura minima</h2>
<p>Una camera 4K con buona resa in poca luce, tre ottiche (24, 50, 85 mm), cavalletto con testa fluida, due microfoni lavalier e uno direzionale, un registratore, un pannello LED, tre dischi per le copie. A noleggio per i soli giorni di ripresa costa meno che comprare.</p>
</section>

<section>{H("Il budget")}
<p>Due versioni dello stesso film. Le cifre sono <b>stime di massima</b>, utili per orientarsi, non preventivi: prima di presentarle a qualcuno vanno sostituite con offerte reali.</p>
{budget}
<p>Nella versione essenziale regia, scrittura e organizzazione le fai tu senza compenso, e chi collabora riceve un rimborso o una cifra concordata. Dove risparmiare senza che si veda: meno città (Verona e Venezia si possono evocare), una troupe di due persone, musica di un solo esecutore. Dove non risparmiare: <b>suono, montaggio, imprevisti</b>.</p>
</section>

<section>{H("Bandi e finanziamenti")}
<div class="box warn"><p><b>Scade il 26 gennaio 2027, ore 12.</b> Regione Toscana, bando 2026 per la produzione di opere cinematografiche e audiovisive (PR FESR 2021–2027, azione 1.3.5). Ai documentari sono riservati 550.000 €, con un massimo di 50.000 € per progetto. Si fa domanda online sul Sistema Fondi Toscana, e almeno una parte delle riprese deve essere in Toscana. <b>Possono partecipare solo imprese di produzione</b>, micro, piccole o medie: un privato deve prima trovare un produttore.</p></div>
<p>I dati vengono da riassunti del bando letti online il 28 dicembre 2026. Il testo ufficiale non è stato consultato: controlla requisiti, percentuali e spese ammesse nel decreto dirigenziale 25599 del 18 novembre 2026. Con meno di un mese a disposizione ha senso solo se un produttore ha già i documenti pronti.</p>
<h2>Le altre strade</h2>
{tab(["Fonte","Che cosa offre","Che cosa fare"],[
("<b>Ministero della Cultura</b><br>contributi selettivi","Scrittura, sviluppo e produzione, documentari compresi. Il bando 2026 è uscito a maggio.","Seguire l’uscita del bando 2027 su cinema.cultura.gov.it. La linea <b>scrittura e sviluppo</b> è la più adatta a questo punto."),
("<b>Emilia-Romagna Film Commission</b>","Sostegno a sviluppo e produzione. Nel 2026 c’è stata una sessione a luglio.","Presentare il blocco Ravenna e Comacchio. Chiedere le date 2027."),
("<b>Comuni e fondazioni</b>","Patrocini, contributi piccoli, spazi gratuiti.","Ravenna, Firenze, Poppi, comuni della Lunigiana, fondazioni bancarie locali, Società Dante Alighieri."),
("<b>Raccolta fondi online</b>","Da poche migliaia di euro, più un primo pubblico.","Partire solo con il trailer già pronto."),
("<b>Televisioni e piattaforme</b>","Preacquisto o acquisto a film finito.","Rai Cultura, Sky Arte, ARTE. Di norma si passa da un produttore.")],w=("28%","34%","38%"))}
<h2>Dove far vedere il film</h2>
<p>Festival di documentari (Firenze ha il Festival dei Popoli, Bologna il Biografilm), poi proiezioni con dibattito nelle città dantesche, scuole, istituti italiani di cultura all’estero, infine televisione o streaming. Molti festival chiedono l’anteprima: non mettere il film online prima di averli sentiti.</p>
</section>

<section>{H("Diritti e permessi")}
<ul><li><b>Testi di Dante.</b> Sono di pubblico dominio. Parafrasi, traduzioni, note e introduzioni moderne invece no. Un’edizione critica recente può essere protetta: indica nei titoli quale hai usato.</li>
<li><b>Musei e beni culturali.</b> Per i luoghi statali l’uso commerciale delle immagini è regolato dall’articolo 108 del Codice dei beni culturali e dal decreto 161 del 2023, modificato dal decreto 108 del 2024. Comuni, diocesi e privati hanno regole proprie. Chiedi a ogni ente un’autorizzazione scritta che copra festival, televisione e internet.</li>
<li><b>Quadri e manoscritti.</b> L’opera è antica, ma la fotografia che la riproduce può avere un proprietario. Chiedi il file e la licenza alla biblioteca o al museo.</li>
<li><b>Musica.</b> Una melodia medievale è libera, la sua incisione no. Se la fai eseguire tu, serve un accordo scritto con i musicisti.</li>
<li><b>Riprese in strada.</b> Il Comune può chiedere l’occupazione di suolo pubblico anche per un solo cavalletto. Verifica per ogni città.</li>
<li><b>Drone.</b> Pilota con attestato, assicurazione, controllo delle zone di volo. I centri storici sono quasi sempre limitati.</li>
<li><b>Persone riconoscibili.</b> Liberatoria firmata prima di accendere la camera.</li></ul>
<h2>Liberatoria per le interviste</h2>
<p class="small">Modello di partenza. Fallo controllare da un legale prima di usarlo, soprattutto per la parte sulla privacy.</p>
<div class="form" style="font:400 10.5pt/1.7 'Alegreya Sans'">
<p>Io sottoscritto/a <span class="ln" style="width:70mm"></span> nato/a a <span class="ln" style="width:44mm"></span> il <span class="ln" style="width:28mm"></span> residente a <span class="ln" style="width:70mm"></span></p>
<p>autorizzo <span class="ln" style="width:62mm"></span> a riprendere la mia immagine e la mia voce per il documentario dal titolo provvisorio «Il pane altrui», e a utilizzarle, anche in parte e dopo il montaggio, nel film e nei suoi materiali promozionali, in ogni Paese, su qualsiasi mezzo (festival, cinema, televisione, internet, scuole), senza limiti di tempo.</p>
<p>L’autorizzazione è data a titolo gratuito / dietro compenso di € <span class="ln" style="width:22mm"></span>. Le riprese non saranno usate in modo da ledere la mia dignità e il mio decoro. Dichiaro di aver ricevuto l’informativa sul trattamento dei dati personali ai sensi del Regolamento UE 2016/679.</p>
<p>Luogo e data <span class="ln" style="width:52mm"></span> &nbsp; Firma <span class="ln" style="width:62mm"></span></p></div>
</section>

<section>{H("Cronologia di Dante")}
{tab(["Data","Fatto","Verifica"],[
("1265","Nasce a Firenze, sotto il segno dei Gemelli","Certa per l’anno"),
("9 febbraio 1277","Atto di dote per il matrimonio con Gemma Donati","Da controllare"),
("11 giugno 1289","Battaglia di Campaldino","Riscontrata"),
("8 giugno 1290","Muore Beatrice","Riscontrata"),
("1295","Iscrizione all’Arte dei medici e speziali","Da controllare"),
("15 giugno – 15 agosto 1300","È uno dei sei priori di Firenze","Riscontrata"),
("Novembre 1301","Carlo di Valois a Firenze, rientrano i Neri","Riscontrata per il periodo"),
("27 gennaio 1302","Prima condanna: multa e confino","Riscontrata; una fonte dà 17 gennaio"),
("10 marzo 1302","Seconda condanna: il rogo","Riscontrata"),
("20 luglio 1304","Sconfitta dei Bianchi alla Lastra","Riscontrata"),
("6 ottobre 1306","Pace tra i Malaspina e il vescovo di Luni","Riscontrata, atto conservato"),
("24 agosto 1313","Muore Arrigo VII a Buonconvento","Da controllare"),
("1315","Rifiuta l’amnistia, nuova condanna anche per i figli","Riscontrata"),
("ca. 1318","Arriva a Ravenna","Discussa, 1316–1320"),
("13–14 settembre 1321","Muore a Ravenna","Riscontrata"),
("1519","Leone X autorizza Firenze a prendere le ossa","Riscontrata"),
("1677","Antonio Santi firma la cassetta","Riscontrata"),
("27 maggio 1865","Le ossa vengono ritrovate","Prevalente, altre fonti 21 o 25"),
("23 marzo 1944 – 19 dicembre 1945","Le ossa sotto il tumulo","Riscontrata")],w=("29%","42%","29%"))}
</section>

<section>{H("Fonti e affidabilità")}
<p>Questo dossier si basa su più ricerche online, lette in sintesi e non sulle pagine complete. «Riscontrata» nella cronologia vuol dire che la data compare in almeno una di quelle fonti. «Da controllare» vuol dire che viene da conoscenze generali e va verificata.</p>
<div class="box warn"><p><b>Prima di registrare la voce.</b> Le citazioni di Dante seguono il testo più diffuso, quello curato da Giorgio Petrocchi, ma non sono state confrontate con l’edizione. Vanno controllate parola per parola. Poi fai rileggere tutto il copione a uno storico: è la spesa più utile del budget.</p></div>
<h2>Da leggere per primi</h2>
<ul><li>Alessandro Barbero, <i>Dante</i>, Laterza, 2020. Il migliore per cominciare.</li>
<li>Marco Santagata, <i>Dante. Il romanzo della sua vita</i>, Mondadori, 2012.</li>
<li>Elisa Brilli e Giuliano Milani, <i>Vite nuove. Biografia e autobiografia di Dante</i>, Carocci, 2021.</li>
<li>Guy P. Raffa, <i>Dante’s Bones</i>, Harvard University Press, 2020. Per il prologo e il capitolo 6.</li></ul>
<h2>Fonti antiche</h2>
<ul><li>Dante: <i>Vita nova</i>, <i>Convivio</i>, <i>Epistole</i>, <i>Commedia</i>.</li><li>Dino Compagni, <i>Cronica</i>. Un testimone diretto, di parte bianca.</li><li>Giovanni Villani, <i>Nuova cronica</i>.</li><li>Giovanni Boccaccio, <i>Trattatello in laude di Dante</i>.</li><li><i>Codice diplomatico dantesco</i>, Salerno Editrice, 2016. Tutti i documenti su Dante e la sua famiglia.</li></ul>
<h2>Siti utili</h2>
<ul><li>digitaldante.columbia.edu: testo, commento e cronologia.</li><li>treccani.it: Enciclopedia Dantesca e Dizionario Biografico.</li><li>danteonline.it: opere e manoscritti, Società Dantesca Italiana.</li><li>turismo.ra.it: luoghi danteschi di Ravenna.</li></ul>
<h2>Film da vedere, per non rifarli</h2>
<ul><li>Pupi Avati, <i>Dante</i>, 2022. Film di finzione: Boccaccio in viaggio verso Ravenna.</li><li>Ric Burns, <i>Dante: Inferno to Paradise</i>, 2024. Documentario in due parti, con attori e studiosi.</li></ul>
</section>

<section>{H("I primi passi")}
<p class="lead">Dieci cose da fare nelle prossime quattro settimane, in quest’ordine.</p>
<ol class="check">
<li>Leggere il copione ad alta voce, da solo, con un cronometro. Segnare dove ti annoi.</li>
<li>Decidere la versione: essenziale o professionale. Tutto il resto dipende da questo.</li>
<li>Leggere la biografia di Barbero e segnare tre episodi che qui mancano.</li>
<li>Scrivere a un consulente storico e chiedergli una lettura del copione.</li>
<li>Se scegli la versione professionale, contattare subito due o tre produttori toscani con la pagina «Il film in una pagina» e chiedere del bando in scadenza.</li>
<li>Scrivere al Museo Dante e al Comune di Ravenna: permessi, cassetta, cerimonia dell’olio.</li>
<li>Andare a Ravenna un fine settimana, anche solo con il telefono. Vedere la tomba all’alba.</li>
<li>Girare e montare il prologo. Dura tre minuti ed è anche il tuo trailer.</li>
<li>Farlo vedere a cinque persone che non amano Dante. Chiedere solo: vuoi sapere come va avanti?</li>
<li>Correggere il copione con quello che hai imparato, e fissare le date delle riprese.</li></ol>
<h2>Tre decisioni che spettano a te</h2>
<ul><li><b>Chi racconta.</b> La tua voce, quella di un attore, o nessuna voce e solo interviste?</li><li><b>Quanto Dante.</b> Il film oggi sta più sulla vita che sul poema. Se vuoi più <i>Commedia</i>, si allunga il capitolo 4 e si accorcia il 2.</li><li><b>Il finale.</b> Con chi legge Dante oggi, come scritto qui, oppure sulla lampada, in silenzio.</li></ul>
</section>
'''.replace('<div id="copione"></div>',copione())

def render(pagine):
    voci=re.findall(r'<h1 data-toc="(\w+)">(.*?)</h1>',CORPO)
    li="".join(f'<li class="{"sub" if k=="sub" else ""}"><span>{t}</span><span>{pagine.get(t,"")}</span></li>' for k,t in voci)
    html=f'<!doctype html><html lang="it"><meta charset="utf-8"><title>Il pane altrui. Dossier per un documentario su Dante</title><style>{CSS}</style><body>{cover()}<section><h1>Indice</h1><ul class="toc">{li}</ul></section>{CORPO}</body></html>'
    (QUI/"dossier.html").write_text(html)
    js=f"""const{{chromium}}=require('playwright');(async()=>{{const b=await chromium.launch();const p=await b.newPage();await p.goto('file://{QUI}/dossier.html');await p.evaluate(()=>document.fonts.ready);await p.pdf({{path:{json.dumps(str(OUT))},preferCSSPageSize:true,printBackground:true,outline:true,tagged:true}});await b.close()}})()"""
    subprocess.run(["node","-e",js],check=True)
    pg={};etich={c[1]:c[0] for c in CAPITOLI}
    for n,page in enumerate(PdfReader(OUT).pages,1):
        if n<=2: continue
        tx=" ".join(page.extract_text().split())[:140]
        for _,t in voci:
            if t not in pg and (etich.get(t,'')+' '+t).strip() in tx: pg[t]=n
    assert len(pg)==len(voci),[t for _,t in voci if t not in pg]
    return pg
p=render({}); q=render(p); assert p==q
print(len(PdfReader(OUT).pages),"pagine",q,"VO",VO,A+IA,B+IB)
