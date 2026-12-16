import type { Project } from '../project';

const project: Project = {
  id: 'bit-bomber',
  order: 40,
  title: 'Bit Bomber',
  thumbnail: {
    src: 'images/bit-bomber/thumbnail.png',
    alt: { en: 'Bit Bomber icon: a white pixel-art bomb', de: 'Bit-Bomber-Icon: eine weiße Pixel-Art-Bombe' }
  },
  pitch: {
    en: 'A 1-bit arcade survival game for Android: every bomb can kill you, and every crater is a way down.',
    de: 'Ein Arcade-Survival-Spiel in 1-Bit-Optik für Android: Jede Bombe kann dich töten, und jeder Krater ist ein Weg nach unten.'
  },
  highlight: {
    en: 'Simulates chain reactions in advance, so no bomb leaves you without a way out.',
    de: 'Berechnet Kettenreaktionen voraus, damit keine Bombe dir den letzten Ausweg nimmt.'
  },
  result: { en: 'Live on Google Play, in 9 languages', de: 'Live auf Google Play, in 9 Sprachen' },
  role: { en: 'Solo: design, code, art and release', de: 'Allein: Design, Code, Grafik und Veröffentlichung' },
  period: { en: 'First built in 2023, last update August 2026', de: 'Entstanden ab 2023, letztes Update August 2026' },
  stack: ['Unity', 'C#', 'Unity Gaming Services', 'Google Play'],
  hero: {
    src: 'media/bit-bomber/hero.webp',
    size: [2169, 972],
    alt: { en: 'Three Bit Bomber screens: gameplay, shop and leaderboard', de: 'Drei Bildschirme aus Bit Bomber: Spiel, Shop und Bestenliste' }
  },
  sections: [
    {
      title: { en: 'A whole product, alone', de: 'Ein ganzes Produkt, allein' },
      body: {
        en: [
          'I took Bit Bomber from an empty project to the store by myself. Besides the game itself, that meant everything around it: tutorials, a shop, unlockable characters, global and monthly leaderboards, friends, ads, purchases and translations.'
        ],
        de: [
          'Ich habe Bit Bomber allein vom leeren Projekt bis in den Store gebracht. Dazu gehörte neben dem Spiel alles drumherum: Tutorials, Shop, freischaltbare Figuren, globale und monatliche Bestenlisten, Freunde, Werbung, Käufe und Übersetzungen.'
        ]
      }
    },
    {
      title: { en: 'The ground is the level', de: 'Der Boden ist das Level' },
      body: {
        en: [
          'The terrain is generated without end from noise and a cellular automaton, then torn open by explosions. Caves, chests and fossils sit below the surface. Dodging well is therefore also a way of digging: you decide where the next hole appears by where you stand.'
        ],
        de: [
          'Das Gelände entsteht endlos aus Rauschen und einem zellulären Automaten und wird dann von Explosionen aufgerissen. Darunter liegen Höhlen, Truhen und Fossilien. Wer gut ausweicht, gräbt also auch: Dein Standort entscheidet, wo das nächste Loch entsteht.'
        ]
      }
    },
    {
      title: { en: 'Hard, but never impossible', de: 'Schwer, aber nie unmöglich' },
      body: {
        en: [
          'Random bombs sometimes left players with no way to survive. In the 2026 update, the game looks ahead before it drops anything. It predicts when and where every bomb will explode, including bombs set off by other bombs. Then it searches for a spot that stays safe and that the player can reach in time.',
          'If there is none, it tries the same bomb at up to five neighbouring positions, and otherwise skips it. I could then raise the pace without making the game unfair.'
        ],
        de: [
          'Zufällige Bomben ließen Spielern manchmal keine Chance. Seit dem Update 2026 schaut das Spiel voraus, bevor es etwas abwirft. Es berechnet, wann und wo jede Bombe explodiert, auch wenn eine Bombe die nächste zündet. Dann sucht es eine Stelle, die sicher bleibt und rechtzeitig erreichbar ist.',
          'Gibt es keine, probiert es dieselbe Bombe an bis zu fünf Nachbarpositionen und lässt sie sonst weg. So konnte ich das Tempo erhöhen, ohne dass das Spiel unfair wird.'
        ]
      },
      diagram: 'safe-field'
    }
  ],
  credits: {
    en: 'Design, code and art by me, plus one asset pack. The original game was made without AI. For the 2026 update I used AI assistance on the forecast system, and the new soundtrack was generated as code in Strudel.',
    de: 'Design, Code und Grafik stammen von mir, dazu kommt ein Asset-Pack. Das ursprüngliche Spiel entstand ohne KI. Beim Update 2026 hat mich KI bei der Vorausberechnung unterstützt, und der neue Soundtrack wurde von einer KI als Code in Strudel erzeugt.'
  },
  links: [
    {
      href: 'https://play.google.com/store/apps/details?id=com.martinwltzko.BitBomber',
      label: { en: 'Get it on Google Play', de: 'Bei Google Play ansehen' }
    }
  ]
};

export default project;
