import type { Project } from '../project';

const project: Project = {
  id: 'sporeshade',
  order: 20,
  title: 'Sporeshade',
  thumbnail: {
    src: 'media/sporeshade/thumbnail.webp',
    alt: { en: 'Sporeshade cover: red glowing fungus with roots', de: 'Titelbild von Sporeshade: rot leuchtender Pilz mit Wurzeln' }
  },
  pitch: {
    en: 'A survivor-like where you are safe only on the mycelium you grow.',
    de: 'Ein Survivor-like, in dem du nur auf deinem eigenen Myzel sicher bist.'
  },
  highlight: {
    en: 'A complete game in three days, with all art drawn by me.',
    de: 'Ein komplettes Spiel in drei Tagen, alle Grafiken selbst gezeichnet.'
  },
  result: {
    en: '#88 of 1,151 in Visuals, Jamsepticeye 2025',
    de: 'Platz 88 von 1.151 in Visuals, Jamsepticeye 2025'
  },
  role: { en: 'Solo: design, code and art', de: 'Allein: Design, Code und Grafik' },
  period: { en: 'October 2025, 3 days', de: 'Oktober 2025, 3 Tage' },
  stack: ['Unity 2D', 'C#', 'Shader Graph', 'Pixel art'],
  hero: {
    src: 'media/sporeshade/upgrades.mp4',
    poster: 'media/sporeshade/upgrades-poster.webp',
    size: [720, 480],
    alt: { en: 'Sporeshade gameplay', de: 'Gameplay aus Sporeshade' },
    caption: {
      en: 'Absorb plants, feed the network, and push the border outwards.',
      de: 'Pflanzen aufnehmen, das Netz füttern, die Grenze nach außen schieben.'
    }
  },
  sections: [
    {
      title: { en: 'One rule drives everything', de: 'Eine Regel treibt alles an' },
      body: {
        en: [
          'Outside your network you can survive only a few seconds. Every plant you absorb makes the network grow, so the safe area is both your health bar and your progress bar. Each upgrade acts on that loop: last longer outside, dash further, or harvest automatically.',
          'The three maps change the same rule through their shape. In Atlantis, for example, rings of water cut the map into lanes.'
        ],
        de: [
          'Außerhalb deines Netzes überlebst du nur wenige Sekunden. Jede aufgenommene Pflanze lässt das Netz wachsen. Der sichere Bereich ist also zugleich Lebensleiste und Fortschritt. Jedes Upgrade greift in diesen Kreislauf ein: länger draußen bleiben, weiter springen oder automatisch ernten.',
          'Die drei Karten verändern dieselbe Regel durch ihre Form. In Atlantis etwa teilen Wasserringe die Karte in Bahnen.'
        ]
      },
      media: [
        {
          src: 'media/sporeshade/upgrades.webp',
          alt: { en: 'Three upgrade cards: Velocity, Robustness, Death Aura', de: 'Drei Upgrade-Karten: Velocity, Robustness, Death Aura' },
          caption: { en: 'Upgrades change how you leave the network.', de: 'Upgrades verändern, wie du das Netz verlässt.' }
        },
        {
          src: 'media/sporeshade/levels.webp',
          alt: { en: 'Level selection with three maps', de: 'Levelauswahl mit drei Karten' },
          caption: { en: 'Three maps, three growth problems.', de: 'Drei Karten, drei Wachstumsprobleme.' }
        }
      ],
      mediaLayout: 'pair'
    },
    {
      title: { en: 'Growing an organic shape', de: 'Eine organische Form wachsen lassen' },
      body: {
        en: [
          'The network blends two growth models. One fills space evenly, the other (diffusion-limited aggregation) branches like coral. A single value moves between them, so I could tune the shape by eye.',
          'Branching growth is expensive to simulate. The work is therefore spread over many frames, with a fixed budget per frame, and the new tiles then appear outwards from the core.'
        ],
        de: [
          'Das Netz mischt zwei Wachstumsmodelle. Das eine füllt Flächen gleichmäßig, das andere (diffusionsbegrenztes Wachstum) verzweigt sich wie eine Koralle. Ein einziger Wert blendet zwischen beiden über, so konnte ich die Form nach Augenmaß einstellen.',
          'Verzweigtes Wachstum ist teuer zu simulieren. Die Arbeit verteilt sich deshalb mit festem Budget auf viele Frames. Die neuen Felder erscheinen dann vom Kern nach außen.'
        ]
      },
      media: [
        {
          src: 'images/sporeshade/sporeshade_1.gif',
          alt: { en: 'The mycelium network spreading over the map', de: 'Das Myzelnetz breitet sich auf der Karte aus' }
        }
      ]
    },
    {
      title: { en: 'What I would do differently', de: 'Was ich heute anders machen würde' },
      body: {
        en: ['I would spend more time on upgrades you can feel right away. Some of them change a number without changing how you play.'],
        de: ['Ich würde mehr Zeit in Upgrades stecken, die man sofort spürt. Einige ändern nur eine Zahl, aber nicht die Spielweise.']
      }
    }
  ],
  credits: {
    en: 'Design, art and game code by me. The growth algorithm goes back to a university exercise and was written with AI assistance. Pathfinding, behaviour trees and damage numbers use third-party Unity packages. Some infrastructure code (event bus, service locator, dependency injection) follows tutorials by git-amend.',
    de: 'Design, Grafik und Spielcode stammen von mir. Der Wachstumsalgorithmus geht auf eine Übungsaufgabe aus der Uni zurück und entstand mit KI-Unterstützung. Wegfindung, Behaviour Trees und Schadenszahlen nutzen Unity-Pakete von Drittanbietern. Teile der Infrastruktur (Event Bus, Service Locator, Dependency Injection) folgen Tutorials von git-amend.'
  },
  links: [
    { href: 'https://martinwltzko.itch.io/sporeshade', label: { en: 'Play on itch.io', de: 'Auf itch.io spielen' } },
    { href: 'https://itch.io/jam/jamsepticeye/rate/3937006', label: { en: 'Jam results', de: 'Jam-Ergebnis' } }
  ]
};

export default project;
