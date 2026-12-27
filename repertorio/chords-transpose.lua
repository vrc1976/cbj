-- v9 | Orientações opcionais e leitura em Helvetica


-- Cifras ChordPro + tonalidade sonora + capotraste + modo cantor.
--
-- No YAML da música, defina:
--   tom-base: G
--
-- No corpo, continue escrevendo normalmente:
-- ```{.chordpro}
-- [G]Mandacaru quando [C]fulorá na [G]seca
-- ```
--
-- O filtro:
--   1) renderiza os acordes sobre a sílaba correta;
--   2) guarda o acorde original em data-original-chord;
--   3) cria os controles "Tonalidade sonora" e "Capotraste";
--   4) injeta o JavaScript que transpõe os acordes no navegador.
--
-- Não requer Python no servidor nem recompilação ao mudar o tom.

local function html_escape(s)
  s = s:gsub("&", "&amp;")
  s = s:gsub("<", "&lt;")
  s = s:gsub(">", "&gt;")
  s = s:gsub('"', "&quot;")
  return s
end

local function parse_line(line)
  local segments = {}
  local pos = 1
  local current_chord = nil

  while true do
    local a, b, chord = line:find("%[([^%]]+)%]", pos)

    if not a then
      local text = line:sub(pos)
      segments[#segments + 1] = {
        chord = current_chord,
        text = text
      }
      break
    end

    local text_before = line:sub(pos, a - 1)

    if current_chord ~= nil or text_before ~= "" then
      segments[#segments + 1] = {
        chord = current_chord,
        text = text_before
      }
    end

    current_chord = chord
    pos = b + 1
  end

  return segments
end

local function render_line(line)
  if line:match("^%s*$") then
    return '<div class="chordpro-spacer" aria-hidden="true"></div>'
  end

  local segments = parse_line(line)
  local rest = line:gsub("%[([^%]]+)%]", ""):gsub("[%s|:%.%-%/]", "")

  local parts = {rest == "" and '<div class="chordpro-line music-instrumental">' or '<div class="chordpro-line">'}

  for _, seg in ipairs(segments) do
    local chord_html = ""

    if seg.chord ~= nil then
      local chord = html_escape(seg.chord)
      chord_html =
        '<span class="chordpro-chord" data-original-chord="' ..
        chord ..
        '">' ..
        chord ..
        '</span>'
    end

    parts[#parts + 1] =
      '<span class="chordpro-segment">' ..
      chord_html ..
      '<span class="chordpro-lyric">' ..
      html_escape(seg.text) ..
      '</span></span>'
  end

  parts[#parts + 1] = '</div>'
  return table.concat(parts, "")
end

function CodeBlock(el)
  if not el.classes:includes("chordpro") then
    return nil
  end

  if not FORMAT:match("html") then
    return el
  end

  local text = el.text:gsub("\r\n", "\n"):gsub("\r", "\n")
  if text:sub(-1) ~= "\n" then
    text = text .. "\n"
  end

  local sung = text:gsub("%[([^%]]+)%]", ""):gsub("[%s|:%.%-%/]", "") ~= ""
  local parts = {sung and '<div class="chordpro" role="group">' or '<div class="chordpro music-instrumental" role="group">'}

  for line in text:gmatch("(.-)\n") do
    parts[#parts + 1] = render_line(line)
  end

  parts[#parts + 1] = '</div>'
  return pandoc.RawBlock("html", table.concat(parts, "\n"))
end

local TRANSPOSE_JS = [=[
<script>
(function () {
  "use strict";

  const NOTE_TO_PC = {
    "C": 0, "C#": 1, "Db": 1,
    "D": 2, "D#": 3, "Eb": 3,
    "E": 4,
    "F": 5, "F#": 6, "Gb": 6,
    "G": 7, "G#": 8, "Ab": 8,
    "A": 9, "A#": 10, "Bb": 10,
    "B": 11
  };

  // Nomes preferidos para tonalidades maiores e menores.
  // A grafia escolhida aqui também orienta a grafia dos acordes exibidos.
  const MAJOR_KEYS = [
    "C", "Db", "D", "Eb", "E", "F",
    "F#", "G", "Ab", "A", "Bb", "B"
  ];

  const MINOR_KEYS = [
    "Cm", "C#m", "Dm", "Ebm", "Em", "Fm",
    "F#m", "Gm", "G#m", "Am", "Bbm", "Bm"
  ];

  const SHARP_NAMES = [
    "C", "C#", "D", "D#", "E", "F",
    "F#", "G", "G#", "A", "A#", "B"
  ];

  const FLAT_NAMES = [
    "C", "Db", "D", "Eb", "E", "F",
    "Gb", "G", "Ab", "A", "Bb", "B"
  ];

  /*
    SHAPE 1 — "Dedilhado":
    reproduz os voicings do guitar.qmd enviado pelo usuário.
    Para os três nomes necessários ao campo de F# que não aparecem
    literalmente no pôster (C#, A#m e E#dim), são usados equivalentes
    enarmônicos / transposição direta no mesmo estilo.
  */
  const SOURCE_GUITAR_SHAPES = {
    "Db":   ["x", 4, "x", 1, 2, 1],
    "C#":   ["x", 4, "x", 1, 2, 1],
    "Ab":   [4, "x", 1, 1, 1, "x"],
    "Eb":   ["x", "x", 1, 3, 4, 3],
    "Bb":   ["x", 1, 0, 3, 3, 1],
    "F":    [1, 0, 3, 2, 1, "x"],
    "C":    [0, 3, 2, 0, 1, 0],
    "G":    [3, "x", 0, 0, 0, "x"],
    "D":    ["x", 0, 0, 2, 3, 2],
    "A":    [0, 0, 2, 2, 2, 0],
    "E":    [0, 2, 2, 1, 0, 0],
    "B":    ["x", 2, 4, 4, 4, "x"],
    "Gb":   [2, "x", 4, 3, 2, "x"],
    "F#":   [2, "x", 4, 3, 2, "x"],

    "Ebm":  ["x", "x", 1, 3, 4, 2],
    "Bbm":  ["x", 1, "x", 3, 2, 1],
    "A#m":  ["x", 1, "x", 3, 2, 1],
    "Fm":   [1, "x", 3, 1, 1, "x"],
    "Cm":   ["x", 3, 1, 0, 1, "x"],
    "Gm":   [3, "x", 0, 3, 3, "x"],
    "Dm":   ["x", 0, 0, 2, 3, 1],
    "Am":   [0, 0, 2, 2, 1, 0],
    "Em":   [0, "x", "x", 0, 0, 0],
    "Bm":   ["x", 2, 4, 4, 3, "x"],
    "F#m":  [2, 0, 4, 2, 2, "x"],
    "C#m":  ["x", "x", 2, 1, 2, 0],
    "G#m":  [4, "x", 1, 1, 0, "x"],
    "D#m":  ["x", "x", 1, 3, 4, 2],

    "Cdim":  ["x", 3, "x", 5, 4, 2],
    "Gdim":  [3, "x", "x", 3, 2, 3],
    "Ddim":  ["x", "x", 0, 1, 3, 1],
    "Adim":  ["x", 0, 1, 2, 1, "x"],
    "Edim":  [0, 1, 2, 0, "x", 0],
    "Bdim":  ["x", 2, 3, 4, 3, "x"],
    "F#dim": [2, 0, "x", 2, 1, 2],
    "C#dim": [0, 4, 2, 0, 2, 0],
    "G#dim": [4, "x", 0, 4, 3, 4],
    "D#dim": ["x", 0, 1, 2, 4, 2],
    "A#dim": [0, 1, 2, 3, 2, 0],

    /* E#dim = Fdim, derivado por transposição do shape de Edim. */
    "E#dim": [1, 2, 3, 1, "x", 1]
  };

  /*
    SHAPE 2 — "Popular":
    formas abertas tradicionais quando elas são usuais; caso contrário,
    shapes móveis de pestana (E-shape / A-shape). Para diminutos,
    usa-se uma forma móvel compacta de tríade.
  */
  const POPULAR_GUITAR_SHAPES = {
    "C":  ["x", 3, 2, 0, 1, 0],
    "Db": ["x", 4, 6, 6, 6, 4],
    "C#": ["x", 4, 6, 6, 6, 4],
    "D":  ["x", "x", 0, 2, 3, 2],
    "Eb": ["x", 6, 8, 8, 8, 6],
    "E":  [0, 2, 2, 1, 0, 0],
    "F":  [1, 3, 3, 2, 1, 1],
    "F#": [2, 4, 4, 3, 2, 2],
    "Gb": [2, 4, 4, 3, 2, 2],
    "G":  [3, 2, 0, 0, 0, 3],
    "Ab": [4, 6, 6, 5, 4, 4],
    "A":  ["x", 0, 2, 2, 2, 0],
    "Bb": ["x", 1, 3, 3, 3, 1],
    "B":  ["x", 2, 4, 4, 4, 2],

    "Cm":  ["x", 3, 5, 5, 4, 3],
    "C#m": ["x", 4, 6, 6, 5, 4],
    "Dm":  ["x", "x", 0, 2, 3, 1],
    "Ebm": ["x", 6, 8, 8, 7, 6],
    "D#m": ["x", 6, 8, 8, 7, 6],
    "Em":  [0, 2, 2, 0, 0, 0],
    "Fm":  [1, 3, 3, 1, 1, 1],
    "F#m": [2, 4, 4, 2, 2, 2],
    "Gm":  [3, 5, 5, 3, 3, 3],
    "G#m": [4, 6, 6, 4, 4, 4],
    "Am":  ["x", 0, 2, 2, 1, 0],
    "Bbm": ["x", 1, 3, 3, 2, 1],
    "A#m": ["x", 1, 3, 3, 2, 1],
    "Bm":  ["x", 2, 4, 4, 3, 2],

    "Cdim":  ["x", 3, 4, 5, 4, "x"],
    "C#dim": ["x", 4, 5, 6, 5, "x"],
    "Ddim":  ["x", 5, 6, 7, 6, "x"],
    "D#dim": ["x", 6, 7, 8, 7, "x"],
    "Edim":  ["x", 7, 8, 9, 8, "x"],
    "E#dim": ["x", 8, 9, 10, 9, "x"],
    "Fdim":  ["x", 8, 9, 10, 9, "x"],
    "F#dim": ["x", 9, 10, 11, 10, "x"],
    "Gdim":  ["x", 10, 11, 12, 11, "x"],
    "G#dim": ["x", 11, 12, 13, 12, "x"],
    "Adim":  ["x", 12, 13, 14, 13, "x"],
    "A#dim": ["x", 13, 14, 15, 14, "x"],
    "Bdim":  ["x", 2, 3, 4, 3, "x"]
  };

  function guitarBaseFret(frets) {
    const pressed = frets.filter(function (value) {
      return typeof value === "number" && value > 0;
    });

    if (pressed.length === 0) return 1;

    const highest = Math.max.apply(null, pressed);
    const lowest = Math.min.apply(null, pressed);

    if (highest <= 5) return 1;
    return lowest;
  }

  function guitarFingeringCode(frets) {
    return frets.map(function (value) {
      return String(value).toUpperCase();
    }).join(" ");
  }

  function guitarChordSVG(frets, label) {
    if (!Array.isArray(frets)) return "";

    const baseFret = guitarBaseFret(frets);
    const width = 80;
    const height = 98;
    const stringX = [12, 23, 34, 45, 56, 67];
    const top = 22;
    const spacing = 10.5;
    const fretCount = 5;
    const bottom = top + spacing * fretCount;

    let svg =
      '<svg class="harmonic-chord-svg" viewBox="0 0 ' + width + ' ' + height + '"' +
      ' role="img" aria-label="' + label + '">' +
      '<rect x="0" y="0" width="' + width + '" height="' + height + '" fill="transparent"/>';

    frets.forEach(function (fret, stringIndex) {
      const x = stringX[stringIndex];

      if (fret === "x") {
        svg += '<text class="harmonic-string-mark" x="' + x + '" y="11">X</text>';
      } else if (fret === 0) {
        svg += '<circle class="harmonic-open-string" cx="' + x + '" cy="8" r="3.3"/>';
      }
    });

    if (baseFret > 1) {
      svg +=
        '<text class="harmonic-base-fret" x="1" y="' +
        (top + spacing * 1.55) + '">' + baseFret + 'ª</text>';
    }

    stringX.forEach(function (x, index) {
      const sw = Math.max(0.75, 1.3 - index * 0.08);
      svg +=
        '<line class="harmonic-string" x1="' + x + '" y1="' + top +
        '" x2="' + x + '" y2="' + bottom + '" stroke-width="' + sw + '"/>';
    });

    for (let fretLine = 0; fretLine <= fretCount; fretLine += 1) {
      const y = top + fretLine * spacing;
      const sw = (fretLine === 0 && baseFret === 1) ? 2.6 : 0.9;

      svg +=
        '<line class="harmonic-fret" x1="' + stringX[0] + '" y1="' + y +
        '" x2="' + stringX[stringX.length - 1] + '" y2="' + y +
        '" stroke-width="' + sw + '"/>';
    }

    frets.forEach(function (fret, stringIndex) {
      if (typeof fret !== "number" || fret <= 0) return;

      const relative = fret - baseFret + 1;
      if (relative < 1 || relative > fretCount) return;

      const x = stringX[stringIndex];
      const y = top + (relative - 0.5) * spacing;

      svg +=
        '<circle class="harmonic-finger" cx="' + x + '" cy="' + y + '" r="3.7"/>';
    });

    svg += '</svg>';
    return svg;
  }

  function harmonicVoicingHTML(chordName, label, frets) {
    if (!Array.isArray(frets)) {
      return '<div class="harmonic-voicing harmonic-voicing-missing">' +
        '<span class="harmonic-voicing-label">' + label + '</span>' +
        '<span>—</span></div>';
    }

    return (
      '<div class="harmonic-voicing">' +
        '<span class="harmonic-voicing-label">' + label + '</span>' +
        guitarChordSVG(frets, chordName + " — " + label) +
        '<code class="harmonic-fingering">' + guitarFingeringCode(frets) + '</code>' +
      '</div>'
    );
  }

  // Afinação padrão, posições relativas ao capo. Tríades e extensões usuais.
  Object.assign(NOTE_TO_PC, {"E#":5,"B#":0,Cb:11,Fb:4});
  const tuning = [4,9,2,7,11,4];
  const formulas = {
    "":[0,4,7],m:[0,3,7],7:[0,4,7,10],m7:[0,3,7,10],
    maj7:[0,4,7,11],"7M":[0,4,7,11],m7M:[0,3,7,11],
    dim:[0,3,6],"°":[0,3,6],dim7:[0,3,6,9],"°7":[0,3,6,9],
    "m7b5":[0,3,6,10],"m75-":[0,3,6,10],"ø":[0,3,6,10],
    "+":[0,4,8],aug:[0,4,8],sus:[0,5,7],sus4:[0,5,7],4:[0,5,7],
    sus2:[0,2,7],"7sus4":[0,5,7,10],sus47:[0,5,7,10],"74":[0,5,7,10],
    9:[0,4,7,10,2],"9sus4":[0,5,7,10,2],add9:[0,4,7,2],
    m9:[0,3,7,10,2],madd9:[0,3,7,2],6:[0,4,7,9],m6:[0,3,7,9],
    "7b9":[0,4,7,10,1],"7#9":[0,4,7,10,3],5:[0,7]
  };
  const cache = new Map();
  function shapes(name) {
    if(cache.has(name)) return cache.get(name);
    const match = normalizeAccidentals(name).match(/^([A-G][#b]?)([^/]*)(?:\/([A-G][#b]?))?$/);
    if(!match) return [];
    const [,root,suffix,low] = match;
    const type = suffix.replace(/[()]/g,"");
    const formula = formulas[type];
    if(!Array.isArray(formula)) return [];
    const bass = NOTE_TO_PC[low || root];
    const notes = formula.filter(i=>!(type==="9sus4" && i===7)).map(i=>mod12(i+NOTE_TO_PC[root]));
    const choices = new Map();
    function add(f, bonus=0) {
      if(!f) return;
      const sounding = f.flatMap((v,i)=> v==="x"?[]:[mod12(tuning[i]+v)]);
      if(sounding[0]!==bass || !notes.every(n=>sounding.includes(n)) ||
         !sounding.slice(1).every(n=>notes.includes(n))) return;
      const pressed = f.filter(v=>v>0);
      const max = Math.max(0,...pressed);
      const span = max - Math.min(max,...pressed);
      const gaps = f.join("").replace(/^x+|x+$/g,"").split("x").length-1;
      const score = bonus + max + span*1.4 + gaps*2 + pressed.length*.6 - sounding.length;
      const id = f.join(",");
      if(!choices.has(id) || choices.get(id).score>score) choices.set(id,{f,score});
    }
    if(!low) {
      const pc=NOTE_TO_PC[root];
      for(const spelling of [root,SHARP_NAMES[pc],FLAT_NAMES[pc]]) {
        add(SOURCE_GUITAR_SHAPES[spelling+suffix],-16);
        add(POPULAR_GUITAR_SHAPES[spelling+suffix],-12);
      }
      const common = {A7:"x02020",B7:"x21202",C7:"x32310",D7:"xx0212",
        E7:"020100",G7:"320001",Am7:"x02010",Dm7:"xx0211",Em7:"020000",
        Bm7:"x20202",Cmaj7:"x32000",Dmaj7:"xx0222",Dsus4:"xx0233"};
      if(common[name]) add([...common[name]].map(v=>v==="x"?v:+v),-18);
    }
    // Busca formas compactas, com até quatro dedos e baixo obrigatório.
    function search(f,started,min,max,count) {
      const i=f.length;
      if(i===6) { add(f); return; }
      search([...f,"x"],started,min,max,count);
      for(const pc of started?notes:[bass]) {
        const v=mod12(pc-tuning[i]);
        if(v>8 || (v && count===4)) continue;
        const a=v?Math.min(min,v):min, b=Math.max(max,v);
        if(b-a<=3) search([...f,v],true,a,b,count+(v?1:0));
      }
    }
    search([],false,12,0,0);
    const result=[...choices.values()].sort((a,b)=>a.score-b.score).slice(0,2);
    cache.set(name,result);
    return result;
  }

  function showSongChords(panel,shape,sound,capo,els) {
    const box=document.querySelector(".harmonic-field-panel");
    box.hidden = !panel.querySelector(".song-diagrams").checked ||
      Boolean(panel.querySelector(".transpose-lyrics-only").checked);
    if(box.hidden) return;
    const names=[...new Set(els.map(e=>e.textContent.trim()).filter(n=>/^[A-G]/.test(n)))];
    box.querySelector(".harmonic-field-title").textContent="Acordes da música ("+names.length+")";
    box.querySelector(".harmonic-field-context").textContent=
      "Som em "+sound+" · Formas em "+shape+" · "+(capo?"Capo na casa "+capo+" · Casas relativas ao capo":"Sem capo");
    const grid=box.querySelector(".harmonic-field-grid");
    grid.replaceChildren();
    for(const name of names) {
      const card=document.createElement("article");
      card.className="harmonic-chord-card";
      const title=document.createElement("strong");
      title.textContent=name;
      const diagrams=document.createElement("div");
      diagrams.className="harmonic-voicings";
      const list=shapes(name);
      diagrams.innerHTML=list.map(({f},i)=>harmonicVoicingHTML(htmlSafe(name),"Opção "+(i+1),f)).join("");
      if(!list.length) {
        diagrams.style.display="block";
        diagrams.textContent="Sem diagrama";
      }
      card.append(title,diagrams);
      grid.append(card);
    }
  }
  function htmlSafe(s) {
    const span=document.createElement("span");
    span.textContent=s;
    return span.innerHTML.replaceAll('"','&quot;');
  }
  function normalizeAccidentals(s) {
    return String(s)
      .replaceAll("♯", "#")
      .replaceAll("♭", "b");
  }

  function mod12(n) {
    return ((n % 12) + 12) % 12;
  }

  function parseKey(key) {
    key = normalizeAccidentals(key).trim();
    const m = key.match(/^([A-G](?:#|b)?)(m)?$/);
    if (!m) return null;

    const pc = NOTE_TO_PC[m[1]];
    if (pc === undefined) return null;

    return {
      pc: pc,
      minor: Boolean(m[2])
    };
  }

  function keyName(pc, minor) {
    return (minor ? MINOR_KEYS : MAJOR_KEYS)[mod12(pc)];
  }

  function prefersFlats(keyLabel) {
    return keyLabel.includes("b") || ["F","Dm","Gm","Cm","Fm"].includes(keyLabel);
  }

  function transposeNote(note, semitones, useFlats) {
    note = normalizeAccidentals(note);
    const pc = NOTE_TO_PC[note];
    if (pc === undefined) return note;

    const names = useFlats ? FLAT_NAMES : SHARP_NAMES;
    return names[mod12(pc + semitones)];
  }

  function transposeChord(chord, semitones, useFlats) {
    chord = normalizeAccidentals(chord).trim();

    // Fundamental no início.
    const m = chord.match(/^([A-G](?:#|b)?)(.*)$/);
    if (!m) return chord;

    const newRoot = transposeNote(m[1], semitones, useFlats);
    let rest = m[2];

    // Baixo de acorde invertido no final: D/F#, C/E etc.
    rest = rest.replace(
      /\/([A-G](?:#|b)?)$/,
      function (_, bass) {
        return "/" + transposeNote(bass, semitones, useFlats);
      }
    );

    return newRoot + rest;
  }

  function initPanel(panel) {
    const baseRaw = panel.dataset.baseKey || "";
    const parsed = parseKey(baseRaw);

    const defaultSoundRaw = panel.dataset.defaultSoundKey || baseRaw;
    const defaultSoundParsed = parseKey(defaultSoundRaw);

    let defaultCapo = Number(panel.dataset.defaultCapo || "0");
    if (!Number.isFinite(defaultCapo)) defaultCapo = 0;
    defaultCapo = Math.max(0, Math.min(12, Math.round(defaultCapo)));

    if (!parsed) {
      panel.classList.add("transpose-panel-error");
      panel.innerHTML =
        '<strong>Transposição:</strong> defina <code>tom-base:</code> ' +
        'no YAML da música (por exemplo, <code>tom-base: G</code>).';
      return;
    }

    const soundSelect = panel.querySelector(".transpose-sound-key");
    const capoSelect = panel.querySelector(".transpose-capo");
    const baseLabel = panel.querySelector(".transpose-base-key");
    const shapeLabel = panel.querySelector(".transpose-shape-key");
    const resetButton = panel.querySelector(".transpose-reset");
    const lyricsOnly = panel.querySelector(".transpose-lyrics-only");
    const twoColumns = panel.querySelector(".transpose-two-columns");

    const names = parsed.minor ? MINOR_KEYS : MAJOR_KEYS;

    names.forEach(function (name, pc) {
      const opt = document.createElement("option");
      opt.value = String(pc);
      opt.textContent = name;
      soundSelect.appendChild(opt);
    });

    for (let capo = 0; capo <= 12; capo += 1) {
      const opt = document.createElement("option");
      opt.value = String(capo);
      if (capo === 0) {
        opt.textContent = "0 (sem capo)";
      } else {
        opt.textContent = String(capo);
      }
      capoSelect.appendChild(opt);
    }

    baseLabel.textContent = keyName(parsed.pc, parsed.minor);

    const initialSound =
      defaultSoundParsed && defaultSoundParsed.minor === parsed.minor
        ? defaultSoundParsed.pc
        : parsed.pc;

    soundSelect.value = String(initialSound);
    capoSelect.value = String(defaultCapo);

    const chordEls = Array.from(
      document.querySelectorAll(".chordpro-chord[data-original-chord]")
    );

    function update() {
      const soundPc = Number(soundSelect.value);
      const capo = Number(capoSelect.value);

      // A forma tocada no violão precisa estar "capo" semitons abaixo
      // da tonalidade sonora escolhida.
      const shapePc = mod12(soundPc - capo);
      const shapeKey = keyName(shapePc, parsed.minor);
      const soundKey = keyName(soundPc, parsed.minor);
      const useFlats = prefersFlats(shapeKey);

      // A cifra original está escrita no tom-base.
      // Alteração aplicada às FORMAS mostradas:
      // (tom sonoro - tom base) - capo
      const delta = mod12(soundPc - parsed.pc - capo);

      chordEls.forEach(function (el) {
        const original = el.dataset.originalChord;
        el.textContent = delta===0 ? original : transposeChord(original, delta, useFlats);
      });

      shapeLabel.textContent = shapeKey;
      showSongChords(panel,shapeKey,soundKey,capo,chordEls);
      scheduleTwoPageFit();
    }

    const guide = document.getElementById("song-guide");
    const toggle = panel.querySelector(".song-guide-toggle");
    const showGuide = toggle.querySelector("input");
    toggle.hidden = !guide;
    function syncGuide() {
      if (guide) guide.hidden = lyricsOnly.checked || !showGuide.checked;
    }
    showGuide.addEventListener("change",syncGuide);
    function updateViewMode() {
      syncGuide();
      const onlyLyrics = Boolean(lyricsOnly && lyricsOnly.checked);
      const useTwoColumns = Boolean(twoColumns && twoColumns.checked);

      document.body.classList.toggle("lyrics-only-mode", onlyLyrics);
      document.body.classList.toggle("two-column-mode", useTwoColumns);

      panel.classList.toggle("lyrics-only-active", onlyLyrics);
      panel.classList.toggle("two-columns-active", useTwoColumns);

      scheduleTwoPageFit();
    }

    panel.querySelector(".song-diagrams").addEventListener("change",update);
    soundSelect.addEventListener("change", update);
    capoSelect.addEventListener("change", update);

    if (lyricsOnly) {
      lyricsOnly.addEventListener("change", () => { updateViewMode(); update(); });
    }

    if (twoColumns) {
      twoColumns.addEventListener("change", updateViewMode);
    }

    if (resetButton) {
      resetButton.addEventListener("click", function () {
        showGuide.checked = false;
        soundSelect.value = String(parsed.pc);
        panel.querySelector(".song-diagrams").checked=false;
        capoSelect.value = "0";
        if (lyricsOnly) {
          lyricsOnly.checked = false;
        }
        if (twoColumns) {
          twoColumns.checked = false;
        }
        update();
        updateViewMode();
      });
    }

    update();
    updateViewMode();
  }

  function initAutoscroll() {
    const dock = document.querySelector(".autoscroll-dock");
    if (!dock) return;

    const slider = dock.querySelector(".autoscroll-slider");
    const state = dock.querySelector(".autoscroll-state");
    if (!slider || !state) return;

    let rafId = null;
    let lastTs = null;

    const MAX_SPEED = 720;
    const DEAD_ZONE = 3;

    function speedFromSlider() {
      const v = Number(slider.value);
      if (Math.abs(v) <= DEAD_ZONE) return 0;

      const sign = v < 0 ? -1 : 1;
      const normalized = Math.abs(v) / 100;
      return sign * Math.pow(normalized, 1.65) * MAX_SPEED;
    }

    function stop() {
      slider.value = "0";
      state.textContent = "parado";
      dock.classList.remove("autoscroll-active");
      lastTs = null;

      if (rafId !== null) {
        cancelAnimationFrame(rafId);
        rafId = null;
      }
    }

    function updateState(speed) {
      if (speed < 0) {
        state.textContent = "subindo";
        dock.classList.add("autoscroll-active");
      } else if (speed > 0) {
        state.textContent = "descendo";
        dock.classList.add("autoscroll-active");
      } else {
        state.textContent = "parado";
        dock.classList.remove("autoscroll-active");
      }
    }

    function tick(ts) {
      const speed = speedFromSlider();

      if (speed === 0) {
        stop();
        return;
      }

      if (lastTs === null) lastTs = ts;
      const dt = Math.min((ts - lastTs) / 1000, 0.05);
      lastTs = ts;

      window.scrollBy(0, speed * dt);

      const maxScroll = Math.max(
        0,
        document.documentElement.scrollHeight - window.innerHeight
      );

      if ((speed < 0 && window.scrollY <= 0) ||
          (speed > 0 && window.scrollY >= maxScroll - 1)) {
        stop();
        return;
      }

      rafId = requestAnimationFrame(tick);
    }

    function onInput() {
      const speed = speedFromSlider();
      updateState(speed);

      if (speed === 0) {
        stop();
        return;
      }

      if (rafId === null) {
        lastTs = null;
        rafId = requestAnimationFrame(tick);
      }
    }

    slider.addEventListener("input", onInput);
    slider.addEventListener("change", onInput);

    document.addEventListener("keydown", function (event) {
      if (event.key === "Escape") stop();
    });

    document.addEventListener("visibilitychange", function () {
      if (document.hidden) stop();
    });

    stop();
  }

  let twoPageFitRaf = null;

  function prepareSongMiniPages() {
    const content = document.querySelector(".song-content");
    if (!content || content.dataset.minipagesReady === "1") return;

    const originalChildren = Array.from(content.children);
    if (originalChildren.length === 0) return;

    const sections = [];

    // Quarto normalmente transforma cada ## em <section class="level2">.
    // Esses sections devem ser tratados como unidades musicais completas.
    const level2 = originalChildren.filter(function (node) {
      return node.matches && node.matches("section.level2");
    });

    if (level2.length > 0) {
      level2.forEach(function (node) {
        node.classList.add("song-section");
        sections.push(node);
      });
    } else {
      // Fallback para HTML sem section-divs: agrupa por H2.
      let current = null;

      originalChildren.forEach(function (node) {
        if (node.matches && node.matches("h2")) {
          current = document.createElement("section");
          current.className = "song-section";
          sections.push(current);
        }

        if (!current) {
          current = document.createElement("section");
          current.className = "song-section";
          sections.push(current);
        }

        current.appendChild(node);
      });
    }

    if (sections.length === 0) return;

    const staging = document.createElement("div");
    staging.className = "song-minipage-staging";
    sections.forEach(function (section) {
      staging.appendChild(section);
    });
    content.appendChild(staging);

    const heights = sections.map(function (section) {
      return Math.max(1, section.getBoundingClientRect().height);
    });

    let splitIndex = 1;

    if (sections.length > 1) {
      const total = heights.reduce(function (a, b) { return a + b; }, 0);
      let cumulative = 0;
      let bestDistance = Infinity;

      for (let i = 1; i <= sections.length - 1; i += 1) {
        cumulative += heights[i - 1];
        const distance = Math.abs(cumulative - total / 2);

        if (distance < bestDistance) {
          bestDistance = distance;
          splitIndex = i;
        }
      }

      splitIndex = Math.max(1, Math.min(sections.length - 1, splitIndex));
    }

    const spread = document.createElement("div");
    spread.className = "song-spread";

    const left = document.createElement("div");
    left.className = "song-page song-page-left";

    const right = document.createElement("div");
    right.className = "song-page song-page-right";

    sections.forEach(function (section, index) {
      if (sections.length === 1 || index < splitIndex) {
        left.appendChild(section);
      } else {
        right.appendChild(section);
      }
    });

    spread.appendChild(left);
    spread.appendChild(right);

    staging.remove();
    content.appendChild(spread);

    content.dataset.minipagesReady = "1";
    content.dataset.minipageSections = String(sections.length);
    content.dataset.minipageSplit = String(splitIndex);
  }

  function measurePageOverflow(page) {
    const available = Math.max(1, page.clientWidth - 8);
    let widest = 0;

    page.querySelectorAll(".chordpro-line").forEach(function (line) {
      const lineRect = line.getBoundingClientRect();
      let rightmost = line.scrollWidth;

      line.querySelectorAll(".chordpro-lyric, .chordpro-chord").forEach(function (el) {
        const rect = el.getBoundingClientRect();
        rightmost = Math.max(rightmost, rect.right - lineRect.left);
      });

      widest = Math.max(widest, rightmost);
    });

    return widest / available;
  }

  function fitOneSongPage(page) {
    page.style.removeProperty("--two-page-chord-size");

    const firstChordPro = page.querySelector(".chordpro");
    if (!firstChordPro) return;

    // Mede usando o tamanho-base específico do modo de duas páginas.
    const baseSize = parseFloat(getComputedStyle(firstChordPro).fontSize);
    if (!Number.isFinite(baseSize) || baseSize <= 0) return;

    const overflowRatio = measurePageOverflow(page);

    // 0.965 deixa uma pequena folga para acordes longos no fim das frases.
    let scale = overflowRatio > 1 ? (0.965 / overflowRatio) : 1;

    // Evita letras minúsculas. Em vez disso, usa toda a largura disponível
    // e só reduz até um limite ainda confortável.
    scale = Math.max(0.58, Math.min(1, scale));

    page.style.setProperty(
      "--two-page-chord-size",
      (baseSize * scale).toFixed(2) + "px"
    );
  }

  function fitTwoPages() {
    twoPageFitRaf = null;

    const pages = Array.from(document.querySelectorAll(".song-page"));

    if (!document.body.classList.contains("two-column-mode") ||
        window.innerWidth < 980) {
      pages.forEach(function (page) {
        page.style.removeProperty("--two-page-chord-size");
      });
      return;
    }

    pages.forEach(fitOneSongPage);

    // Uma segunda medição curta corrige diferenças causadas por acordes
    // transpostos mais largos e arredondamento de pixels.
    requestAnimationFrame(function () {
      pages.forEach(function (page) {
        const ratio = measurePageOverflow(page);

        if (ratio > 1.015) {
          const current = parseFloat(
            getComputedStyle(page.querySelector(".chordpro")).fontSize
          );

          if (Number.isFinite(current) && current > 0) {
            const corrected = Math.max(15, current * (0.975 / ratio));
            page.style.setProperty(
              "--two-page-chord-size",
              corrected.toFixed(2) + "px"
            );
          }
        }
      });
    });
  }

  function scheduleTwoPageFit() {
    if (twoPageFitRaf !== null) {
      cancelAnimationFrame(twoPageFitRaf);
    }

    twoPageFitRaf = requestAnimationFrame(fitTwoPages);
  }

  function init() {
    prepareSongMiniPages();
    document.querySelectorAll(".transpose-panel").forEach(initPanel);
    initAutoscroll();

    window.addEventListener("resize", scheduleTwoPageFit);
    scheduleTwoPageFit();
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", init);
  } else {
    init();
  }
})();
</script>
]=]

local function transpose_panel(base_key, default_sound_key, default_capo)
  local key = html_escape(base_key)
  local sound_key = html_escape(default_sound_key or base_key)
  local capo = html_escape(tostring(default_capo or "0"))

  return pandoc.RawBlock("html", [=[
<div class="transpose-panel"
     data-base-key="]=] .. key .. [=["
     data-default-sound-key="]=] .. sound_key .. [=["
     data-default-capo="]=] .. capo .. [=[">
  <div class="transpose-field transpose-original">
    <span class="transpose-label">Tom base</span>
    <strong class="transpose-base-key">]=] .. key .. [=[</strong>
  </div>

  <label class="transpose-field">
    <span class="transpose-label">Tonalidade sonora</span>
    <select class="transpose-sound-key" aria-label="Tonalidade sonora"></select>
  </label>

  <label class="transpose-field instrument-only">
    <span class="transpose-label">Capotraste</span>
    <select class="transpose-capo" aria-label="Casa do capotraste"></select>
  </label>

  <div class="transpose-field transpose-shape instrument-only">
    <span class="transpose-label">Acordes exibidos</span>
    <strong class="transpose-shape-key"></strong>
  </div>

  <label class="transpose-view-toggle">
    <input type="checkbox" class="transpose-lyrics-only">
    <span>Somente letra (cantores)</span>
  </label>

  <label class="transpose-view-toggle">
    <input type="checkbox" class="transpose-two-columns">
    <span>Duas colunas</span>
  </label>

  <label class="transpose-view-toggle instrument-only">
    <input type="checkbox" class="song-diagrams" aria-controls="song-diagrams">
    <span>Acordes da música</span>
  </label>
  <label class="transpose-view-toggle instrument-only song-guide-toggle" hidden>
    <input type="checkbox" aria-controls="song-guide">
    <span>Orientações</span>
  </label>
  <button type="button" class="transpose-reset">Original</button>
</div>

<section id="song-diagrams" class="harmonic-field-panel" hidden aria-label="Acordes da música para violão">
  <div class="harmonic-field-heading">
    <div>
      <h3 class="harmonic-field-title">Acordes da música</h3>
      <p class="harmonic-field-context"></p>
    </div>
    <span class="harmonic-field-legend">6ª → 1ª corda · X = não tocar · 0 = solta</span>
  </div>
  <div class="harmonic-field-grid"></div>
</section>

<div class="autoscroll-dock" aria-label="Controle de rolagem automática">
  <div class="autoscroll-head">
    <span class="autoscroll-title">Rolagem</span>
    <span class="autoscroll-state">parado</span>
  </div>

  <div class="autoscroll-control">
    <span class="autoscroll-direction" aria-hidden="true">↑</span>
    <input class="autoscroll-slider"
           type="range"
           min="-100"
           max="100"
           value="0"
           step="1"
           aria-label="Rolagem automática: esquerda sobe, centro para, direita desce">
    <span class="autoscroll-direction" aria-hidden="true">↓</span>
  </div>
</div>
]=])
end

function Pandoc(doc)
  if not FORMAT:match("html") then
    return doc
  end

  -- Mantém introdução, forma e eventual sugestão de dedilhado em largura total.
  -- A partir do primeiro cabeçalho H2 começa a área que pode virar duas colunas.
  local prefix_blocks = {}
  local song_blocks = {}
  local song_started = false

  for _, block in ipairs(doc.blocks) do
    if not song_started and ((block.t == "Header" and block.level == 2)
        or (block.t == "RawBlock" and block.text:find('<div class="chordpro',1,true))) then
      song_started = true
    end

    if song_started then
      song_blocks[#song_blocks + 1] = block
    else
      prefix_blocks[#prefix_blocks + 1] = block
    end
  end

  -- Se a página não tiver H2, ainda assim envolve todo o conteúdo musical.
  if #song_blocks == 0 then
    song_blocks = prefix_blocks
    prefix_blocks = {}
  end

  local new_blocks = {}
  local base_meta = doc.meta["tom-base"]
  local sound_meta = doc.meta["tom-sonoro"]
  local capo_meta = doc.meta["capo"]

  if base_meta ~= nil then
    local base_key = pandoc.utils.stringify(base_meta)

    local default_sound_key = base_key
    if sound_meta ~= nil then
      default_sound_key = pandoc.utils.stringify(sound_meta)
    end

    local default_capo = "0"
    if capo_meta ~= nil then
      default_capo = pandoc.utils.stringify(capo_meta)
    end

    new_blocks[#new_blocks + 1] =
      transpose_panel(base_key, default_sound_key, default_capo)
  else
    new_blocks[#new_blocks + 1] = pandoc.RawBlock("html", [=[
<div class="transpose-panel transpose-panel-error">
  <strong>Transposição:</strong>
  defina <code>tom-base:</code> no YAML da música.
</div>
]=])
  end

  if #prefix_blocks > 0 then
    new_blocks[#new_blocks + 1] = pandoc.Div(prefix_blocks,
      pandoc.Attr("song-guide", {"song-guide"}, {hidden="hidden"}))
  end
  -- Marca apenas o título instrumental, sem ocultar subseções cantadas.
  for i, b in ipairs(song_blocks) do
    if b.t == "Header" then
      local instrumental = false
      for j=i+1,#song_blocks do
        local item = song_blocks[j]
        if item.t == "Header" then break end
        if item.t == "RawBlock" and item.text:find('class="chordpro music-instrumental"',1,true) then
          instrumental = true
        elseif item.t == "RawBlock" or item.t == "Para" then
          instrumental = false
          break
        end
      end
      if instrumental then
        b.classes:insert("music-instrumental-heading")
        song_blocks[i] = b
      end
    end
  end

  new_blocks[#new_blocks + 1] =
    pandoc.Div(song_blocks, pandoc.Attr("", {"song-content"}))

  new_blocks[#new_blocks + 1] = pandoc.RawBlock("html", TRANSPOSE_JS)

  doc.blocks = new_blocks
  return doc
end
