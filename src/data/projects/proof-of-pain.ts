import type { Project } from '../project';

const project: Project = {
  id: 'proof-of-pain',
  order: 60,
  title: 'Proof of Pain',
  thumbnail: {
    src: 'images/proof-of-pain/thumbnail.png',
    alt: { en: 'Proof of Pain title image', de: 'Titelbild von Proof of Pain' }
  },
  pitch: {
    en: 'An incremental game where getting hurt is how you earn money.',
    de: 'Ein Incremental Game, in dem du Geld verdienst, indem du Schaden nimmst.'
  },
  highlight: {
    en: 'Balanced with a simulator that plays 30 rounds in an instant.',
    de: 'Ausbalanciert mit einem Simulator, der 30 Runden auf einen Schlag durchrechnet.'
  },
  result: {
    en: '#18 of 341 in Theme, GameName Game Jam 2026',
    de: 'Platz 18 von 341 in Theme, GameName Game Jam 2026'
  },
  role: { en: 'Solo: design, code and balancing', de: 'Allein: Design, Code und Balancing' },
  period: { en: 'April 2026, 1 week plus an update', de: 'April 2026, 1 Woche plus Update' },
  stack: ['Unity 6', 'C#', 'Python', 'Blender'],
  hero: {
    src: 'media/proof-of-pain/building.mp4',
    poster: 'media/proof-of-pain/building.webp',
    size: [800, 500],
    alt: { en: 'Placing turrets in the arena', de: 'Geschütztürme werden in der Arena platziert' },
    caption: { en: 'You place turrets so that they hit you.', de: 'Du platzierst Geschütztürme so, dass sie dich treffen.' }
  },
  sections: [
    {
      title: { en: 'It started as a puzzle', de: 'Am Anfang war es ein Puzzle' },
      body: {
        en: [
          'The first version was a puzzle in the spirit of the wolf, the goat and the cabbage: you push cubes of fire, gas, water and ice, and some of them must never meet. The rules worked, but solving them was no fun. After two days I dropped the idea and kept the grid.'
        ],
        de: [
          'Die erste Version war ein Puzzle nach Art von Wolf, Ziege und Kohlkopf: Du schiebst Würfel aus Feuer, Gas, Wasser und Eis, und manche dürfen sich nie treffen. Die Regeln funktionierten, aber das Lösen machte keinen Spaß. Nach zwei Tagen habe ich die Idee verworfen und das Raster behalten.'
        ]
      },
      media: [
        {
          src: 'media/proof-of-pain/puzzle-before.webp',
          alt: {
            en: 'Coloured cubes leave trails of gas, ice and fire on a grid',
            de: 'Farbige Würfel hinterlassen Spuren aus Gas, Eis und Feuer auf einem Raster'
          },
          caption: { en: 'Every cube leaves a trail of its element.', de: 'Jeder Würfel hinterlässt eine Spur seines Elements.' }
        },
        {
          src: 'media/proof-of-pain/puzzle-after.webp',
          alt: {
            en: 'The gas trail has burnt and fire has spread around it',
            de: 'Die Gasspur ist verbrannt, ringsum hat sich Feuer ausgebreitet'
          },
          caption: { en: 'Fire meets gas, and the whole trail goes up.', de: 'Feuer trifft auf Gas, und die ganze Spur geht hoch.' }
        }
      ],
      mediaLayout: 'pair'
    },
    {
      title: { en: 'Players stood still', de: 'Die Spieler blieben stehen' },
      body: {
        en: [
          'In the jam version, the best strategy was to stand next to the grinder and wait. Several players wrote the same thing: there was no reason to move. In the update, grenades carry upgrades. They land somewhere in the arena, and you have to decide whether the upgrade is worth leaving your spot.'
        ],
        de: [
          'In der Jam-Version war es am besten, neben der Walze zu stehen und zu warten. Mehrere Spieler schrieben dasselbe: Es gab keinen Grund, sich zu bewegen. Im Update bringen Granaten Upgrades. Sie landen irgendwo in der Arena, und du musst entscheiden, ob das Upgrade es wert ist, deinen Platz zu verlassen.'
        ]
      },
      media: [
        {
          src: 'media/proof-of-pain/arena.webp',
          alt: { en: 'Arena with lasers, turrets and two grinders', de: 'Arena mit Lasern, Geschütztürmen und zwei Walzen' },
          caption: { en: 'An early-game layout in the jam version.', de: 'Ein frühes Layout in der Jam-Version.' }
        },
        {
          src: 'media/proof-of-pain/upgrades.mp4',
          alt: { en: 'The upgrade screen with the balance chart', de: 'Der Upgrade-Bildschirm mit dem Kontoverlauf' },
          caption: { en: 'Upgrades, with your balance drawn as a stock chart.', de: 'Upgrades, dazu der Kontostand als Börsenchart.' }
        }
      ],
      mediaLayout: 'pair'
    },
    {
      title: { en: 'Balancing without guessing', de: 'Balancing ohne Raten' },
      body: {
        en: [
          'In an incremental game, one wrong number ruins minute ten. So the economy also exists as a small Python simulator that plays 30 rounds for a poor, an average and an optimised layout. I could compare ideas before touching the game.'
        ],
        de: [
          'In einem Incremental Game ruiniert eine falsche Zahl die zehnte Minute. Deshalb gibt es die Spielökonomie zusätzlich als kleinen Python-Simulator, der 30 Runden mit schlechtem, mittlerem und optimalem Aufbau durchspielt. So konnte ich Ideen vergleichen, bevor ich das Spiel anfassen musste.'
        ]
      },
      media: [
        {
          src: 'media/proof-of-pain/balance-sim.webp',
          alt: {
            en: 'Four charts comparing poor, average and optimised layouts over 30 rounds',
            de: 'Vier Diagramme vergleichen schlechte, mittlere und optimale Aufbauten über 30 Runden'
          },
          caption: {
            en: 'Simulator output: round payout, balance, combo and purchases for three skill levels.',
            de: 'Ausgabe des Simulators: Auszahlung, Kontostand, Combo und Käufe für drei Könnensstufen.'
          }
        }
      ]
    },
    {
      title: { en: 'Many explosions at once', de: 'Viele Explosionen auf einmal' },
      body: {
        en: [
          'Turrets and grenades blow up many grid cells in the same moment. Guided by the profiler, I moved particles and projectiles into object pools, skip effects that are off screen and run at most one explosion per cell.'
        ],
        de: [
          'Geschütztürme und Granaten sprengen viele Felder im selben Moment. Mit Blick in den Profiler habe ich Partikel und Geschosse auf Object Pools umgestellt. Effekte außerhalb des Bilds starten gar nicht, und pro Feld läuft höchstens eine Explosion.'
        ]
      }
    },
    {
      title: { en: 'What I would do differently', de: 'Was ich heute anders machen würde' },
      body: {
        en: ['I would invest in the visuals earlier. The systems were solid, but the first impression did not show it.'],
        de: ['Ich würde früher in die Optik investieren. Die Systeme waren solide, aber der erste Eindruck hat das nicht gezeigt.']
      }
    }
  ],
  credits: {
    en: 'Design and game code by me. I sculpted the main character; the turrets come from an asset pack and the textures from online sources. Some infrastructure code follows tutorials by git-amend.',
    de: 'Design und Spielcode stammen von mir. Die Hauptfigur habe ich selbst modelliert, die Geschütztürme kommen aus einem Asset-Pack und die Texturen aus dem Internet. Teile der Infrastruktur folgen Tutorials von git-amend.'
  },
  links: [
    { href: 'https://martinwltzko.itch.io/proof-of-pain', label: { en: 'Play on itch.io', de: 'Auf itch.io spielen' } },
    { href: 'https://itch.io/jam/game-name-game-jam-1/rate/4471178', label: { en: 'Jam results', de: 'Jam-Ergebnis' } }
  ]
};

export default project;
