import type { Project } from '../project';

const project: Project = {
  id: 'containment',
  order: 50,
  title: 'Containment',
  thumbnail: {
    src: 'media/containment/thumbnail.webp',
    alt: { en: 'Containment cover: the title on an old monitor', de: 'Titelbild von Containment: der Titel auf einem alten Monitor' }
  },
  pitch: {
    en: 'A horror game about a night shift: keep the rooms stable, and do not run out of power.',
    de: 'Ein Horrorspiel über eine Nachtschicht: Halte die Räume stabil, ohne dass dir der Strom ausgeht.'
  },
  highlight: {
    en: 'Story days assembled in my own editor tool, tension from one shared power budget.',
    de: 'Die Spieltage entstanden im eigenen Editor-Tool, die Spannung aus einem geteilten Strombudget.'
  },
  result: {
    en: '#23 of 479 in Sound Design and #28 in Story, Scream Jam 2023',
    de: 'Platz 23 von 479 in Sound Design und Platz 28 in Story, Scream Jam 2023'
  },
  role: { en: 'Solo: design, code, level and sound', de: 'Allein: Design, Code, Level und Sound' },
  period: { en: 'October 2023, 1 week', de: 'Oktober 2023, 1 Woche' },
  stack: ['Unity', 'C#', 'FMOD', 'Blender'],
  hero: {
    src: 'media/containment/control-room.webp',
    size: [1280, 720],
    alt: { en: 'A dim control room with a desk, a monitor and a terminal', de: 'Ein dunkler Kontrollraum mit Pult, Monitor und Terminal' },
    caption: { en: 'The control room, where you spend your shift.', de: 'Der Kontrollraum, in dem du deine Schicht verbringst.' }
  },
  sections: [
    {
      title: { en: 'Too many rooms, too little power', de: 'Zu viele Räume, zu wenig Strom' },
      body: {
        en: [
          'A voice reads out a code. You look it up in the terminal, find out which conditions that incident cannot stand, and adjust temperature, light or noise in the room. Every adjustment draws power from the same budget, so helping one room means neglecting another.',
          'Incidents are plain data: a set of limits for temperature, light and noise. Adding a new one takes no new code.'
        ],
        de: [
          'Eine Stimme liest einen Code vor. Du schlägst ihn im Terminal nach, findest heraus, welche Bedingungen der Vorfall nicht verträgt, und regelst Temperatur, Licht oder Geräusche im Raum. Jede Änderung zieht Strom aus demselben Budget. Wer einem Raum hilft, vernachlässigt also einen anderen.',
          'Vorfälle sind reine Daten: Grenzwerte für Temperatur, Licht und Geräusche. Ein neuer Vorfall braucht keinen neuen Code.'
        ]
      },
      media: [
        {
          src: 'media/containment/room-list.webp',
          alt: { en: 'A printed list of incident codes for Room05', de: 'Eine gedruckte Liste mit Vorfall-Codes für Room05' },
          caption: { en: 'Each room has its own list of possible incidents.', de: 'Jeder Raum hat eine eigene Liste möglicher Vorfälle.' }
        },
        {
          src: 'media/containment/camera.webp',
          alt: { en: 'A security monitor showing a storage room', de: 'Ein Überwachungsmonitor zeigt einen Lagerraum' },
          caption: { en: 'You see the rooms only through cameras.', de: 'Die Räume siehst du nur über Kameras.' }
        }
      ],
      mediaLayout: 'pair'
    },
    {
      title: { en: 'A tool for building days', de: 'Ein Werkzeug, um Tage zu bauen' },
      body: {
        en: [
          'The part I was proudest of is the Story Composer, a tool I built inside the Unity editor. A day is a chain of blocks. Each block can play a voice line and trigger events in the room, then it waits: either for a set time or until the player has done something. That let me assemble and reorder a whole day without writing code, and jump to any block to test it.',
          'Today I would build it very differently. The blocks are linked by typed names, and a story can only run in a single line. For one week and one developer, it was exactly enough.'
        ],
        de: [
          'Am stolzesten war ich auf den Story Composer, ein Werkzeug, das ich im Unity-Editor gebaut habe. Ein Tag ist eine Kette aus Blöcken. Jeder Block kann eine Sprachzeile abspielen und im Raum etwas auslösen. Dann wartet er: entweder eine feste Zeit oder bis der Spieler etwas getan hat. So konnte ich einen ganzen Tag ohne Code zusammensetzen und umstellen und zum Testen zu jedem Block springen.',
          'Heute würde ich ihn grundlegend anders bauen. Die Blöcke sind über eingetippte Namen verbunden, und eine Geschichte kann nur geradeaus laufen. Für eine Woche und einen Entwickler war das genau genug.'
        ]
      },
      diagram: 'story-chain'
    },
    {
      title: { en: 'What players taught me', de: 'Was ich von Spielern gelernt habe' },
      body: {
        en: [
          'Players praised the atmosphere, but several did not understand the control panel. The dials changed numbers without showing any effect in the room. Since then I plan the feedback for an action before I build the action.'
        ],
        de: [
          'Die Atmosphäre kam gut an, aber einige verstanden das Bedienfeld nicht. Die Regler änderten Zahlen, ohne dass man im Raum eine Wirkung sah. Seitdem plane ich die Rückmeldung einer Aktion, bevor ich die Aktion baue.'
        ]
      }
    }
  ],
  credits: {
    en: 'All code by me. Some models are mine, others come from the Synty Sci-Fi Space pack. The voice lines are AI-generated.',
    de: 'Der gesamte Code stammt von mir. Einige Modelle sind von mir, andere aus dem Sci-Fi-Space-Pack von Synty. Die Sprachaufnahmen sind KI-generiert.'
  },
  links: [
    { href: 'https://martinwltzko.itch.io/containment', label: { en: 'Play on itch.io', de: 'Auf itch.io spielen' } },
    { href: 'https://itch.io/jam/scream-jam-2023/rate/2330502', label: { en: 'Jam results', de: 'Jam-Ergebnis' } }
  ]
};

export default project;
