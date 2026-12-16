import type { Project } from '../project';

const project: Project = {
  id: 'pixel-engine',
  order: 10,
  title: 'PixelEngine',
  featured: true,
  thumbnail: {
    src: 'media/pixel-engine/water.webp',
    alt: {
      en: 'A pink tree on a hillside above deep blue water in PixelEngine',
      de: 'Ein pinker Baum auf einem Hang über tiefblauem Wasser in der PixelEngine'
    }
  },
  pitch: {
    en: 'A 2D engine in Rust, with simulated water, real-time global illumination and endless generated worlds.',
    de: 'Eine 2D-Engine in Rust mit simuliertem Wasser, globaler Beleuchtung in Echtzeit und endlosen generierten Welten.'
  },
  highlight: {
    en: 'Designed by me, built with AI agents: a test of how far directed AI development can go on complex software.',
    de: 'Von mir entworfen, mit KI-Agenten gebaut: ein Test, wie weit gelenkte KI-Entwicklung bei komplexer Software trägt.'
  },
  result: {
    en: '1,800 commits, 3,900+ automated tests',
    de: '1.800 Commits, über 3.900 automatische Tests'
  },
  role: {
    en: 'Solo: architecture, system design, direction and review of AI agents',
    de: 'Allein: Architektur, Systemdesign, Steuerung und Abnahme der KI-Agenten'
  },
  period: { en: 'Since August 2025', de: 'Seit August 2025' },
  stack: ['Rust', 'wgpu / WebGPU', 'WGSL compute', 'C# scripting', 'WebAssembly'],
  hero: {
    src: 'media/pixel-engine/hill.mp4',
    poster: 'media/pixel-engine/hill.webp',
    size: [1200, 568],
    alt: {
      en: 'The player stands on a generated hill next to a giant pink mushroom-shaped tree',
      de: 'Die Spielfigur steht auf einem generierten Hügel neben einem riesigen pinken Baum'
    },
    caption: {
      en: 'Day to night in real engine footage. Terrain, plants and biome come from a single world seed.',
      de: 'Vom Tag zur Nacht, aufgenommen in der Engine. Gelände, Pflanzen und Biom entstehen aus einem einzigen Welt-Seed.'
    }
  },
  sections: [
    {
      title: { en: 'Why build an engine?', de: 'Warum eine eigene Engine?' },
      body: {
        en: [
          'I wanted an engine that does two things well: water that behaves like matter, and light that reacts to it. LibGDX was too limiting, and my MonoGame renderer, which carried a full jam game, could not ship to the browser. Rust and wgpu run on desktop and on the web.'
        ],
        de: [
          'Ich wollte eine Engine, die zwei Dinge gut kann: Wasser, das sich wie Materie verhält, und Licht, das darauf reagiert. LibGDX war zu eingeschränkt, und mein Renderer in MonoGame trug zwar ein ganzes Jam-Spiel, lief aber nicht im Browser. Rust und wgpu laufen auf dem Desktop und im Web.'
        ]
      }
    },
    {
      title: { en: 'How I worked with AI agents', de: 'Wie ich mit KI-Agenten gearbeitet habe' },
      body: {
        en: [
          'I wanted to know whether agents can handle engine programming. I designed each feature and turned it into a plan with clear acceptance criteria. Agents carried it out; automated checks and a look at the running game decided whether a step was done.',
          'Through an MCP server, the agents can start the game, read the state of the world and take screenshots, so they see the result instead of guessing. Claude is co-author on about 60% of the commits.'
        ],
        de: [
          'Ich wollte wissen, ob Agenten Engine-Programmierung beherrschen. Jedes Feature habe ich selbst entworfen und in einen Plan mit klaren Abnahmekriterien übersetzt. Die Agenten haben ihn umgesetzt. Ob ein Schritt fertig war, entschieden automatische Prüfungen und der Blick ins laufende Spiel.',
          'Über einen MCP-Server können die Agenten das Spiel starten, den Zustand der Welt auslesen und Screenshots machen. So sehen sie das Ergebnis, statt zu raten. Bei rund 60 % der Commits ist Claude Co-Autor.'
        ]
      },
      diagram: 'agent-workflow'
    },
    {
      title: { en: 'The systems', de: 'Die Systeme' },
      body: {
        en: ['Four systems carry most of the engine:'],
        de: ['Vier Systeme tragen den größten Teil der Engine:']
      },
      points: {
        en: [
          'Water: a cellular automaton on the GPU, in whole numbers, so the same input always gives the same result.',
          'Light: global illumination with radiance cascades. Terrain blocks it, water carries it.',
          'Worlds: generated from seed and position only, so a chunk looks the same in any loading order. Tests check exactly that.',
          'Gameplay: C# that reloads while the game runs on desktop. The same code also runs in the browser.'
        ],
        de: [
          'Wasser: ein zellulärer Automat auf der GPU. Er rechnet mit ganzen Zahlen, dieselbe Eingabe ergibt also immer dasselbe Ergebnis.',
          'Licht: globale Beleuchtung mit Radiance Cascades. Gelände verdeckt es, durch Wasser dringt es hindurch.',
          'Welten: entstehen nur aus Seed und Position und sehen deshalb in jeder Ladereihenfolge gleich aus. Genau das prüfen Tests.',
          'Gameplay: C#, das auf dem Desktop im laufenden Spiel neu lädt. Derselbe Code läuft auch im Browser.'
        ]
      },
      media: [
        {
          src: 'media/pixel-engine/sea.mp4',
          alt: {
            en: 'Hillside with a tree above a body of deep blue water',
            de: 'Hang mit einem Baum über tiefblauem Wasser'
          },
          caption: { en: 'Waves and shafts of light at midday.', de: 'Wellen und Lichtstrahlen am Tag.' }
        },
        {
          src: 'media/pixel-engine/lantern.webp',
          alt: {
            en: 'The player in a dark cave, lit by a lantern that reflects in the water below',
            de: 'Die Figur in einer dunklen Höhle, beleuchtet von einer Laterne, die sich im Wasser spiegelt'
          },
          caption: {
            en: 'At night, the lantern lights its surroundings and reflects in the water.',
            de: 'Nachts leuchtet die Laterne die Umgebung aus und spiegelt sich im Wasser.'
          }
        }
      ],
      mediaLayout: 'pair'
    },

    {
      title: { en: 'What I learned', de: 'Was ich gelernt habe' },
      body: {
        en: [
          'Agents carry out a precise plan quickly but rarely notice when the plan is wrong. The hard part moved from writing code to setting boundaries and spotting wrong assumptions early.'
        ],
        de: [
          'Agenten setzen einen genauen Plan schnell um, merken aber selten, wenn er falsch ist. Schwierig war deshalb weniger das Schreiben von Code als das Festlegen von Grenzen und das frühe Erkennen falscher Annahmen.'
        ]
      }
    }
  ],
  credits: {
    en: 'Design, architecture and direction are mine. Much of the implementation was written by AI agents under my direction. The source is currently private.',
    de: 'Design, Architektur und Steuerung stammen von mir. Einen großen Teil der Umsetzung haben KI-Agenten nach meinen Vorgaben geschrieben. Der Quellcode ist derzeit nicht öffentlich.'
  },
  links: [
    {
      href: '/play/pixel-engine/',
      label: { en: 'Play the sandbox in your browser', de: 'Sandbox im Browser spielen' }
    }
  ]
};

export default project;
