export type Locale = 'en' | 'de';

export const siteCopy = {
  en: {
    title: 'martinwltzko',
    description: 'Portfolio of martinwltzko, featuring games, tools, and interactive projects.',
    aboutLabel: 'About martinwltzko',
    portraitAlt: 'Portrait of martinwltzko',
    introduction:
      'I build games, Unity tools, and small experiences with a focus on readable systems, tactile moments, and playful details. Want to say hi or chat about game development? Feel free to reach out!',
    socialLabel: 'Social links',
    physicsInstructions: 'hold left click to draw.\nright click to spawn cubes.',
    projectsTitle: 'recent projects',
    openProject: 'Open details for',
    viewProject: 'View project',
    projectLabel: 'Project',
    closeProject: 'Close project details',
    openGamePage: 'Open game page',
    showPrevious: 'Show previous screenshot',
    showNext: 'Show next screenshot',
    showScreenshot: 'Show screenshot',
    legalLabel: 'Imprint',
    legalNavLabel: 'Legal',
    languageLabel: 'Language',
    languageSwitchLabel: 'Deutsch',
    languageSwitchHref: '/de/'
  },
  de: {
    title: 'martinwltzko',
    description: 'Portfolio von martinwltzko mit Spielen, Tools und interaktiven Projekten.',
    aboutLabel: 'Über martinwltzko',
    portraitAlt: 'Porträt von martinwltzko',
    introduction:
      'Ich entwickle Spiele, Unity-Tools und kleine interaktive Erlebnisse – mit einem Fokus auf verständliche Systeme, greifbare Momente und spielerische Details. Wenn du Hallo sagen oder über Spieleentwicklung sprechen möchtest, schreib mir gerne!',
    socialLabel: 'Social-Links',
    physicsInstructions: 'linke maustaste gedrückt halten zum zeichnen.\nrechte maustaste für würfel.',
    projectsTitle: 'Aktuelle Projekte',
    openProject: 'Details öffnen für',
    viewProject: 'Projekt ansehen',
    projectLabel: 'Projekt',
    closeProject: 'Projektdetails schließen',
    openGamePage: 'Spielseite öffnen',
    showPrevious: 'Vorherigen Screenshot anzeigen',
    showNext: 'Nächsten Screenshot anzeigen',
    showScreenshot: 'Screenshot anzeigen',
    legalLabel: 'Impressum',
    legalNavLabel: 'Rechtliches',
    languageLabel: 'Sprache',
    languageSwitchLabel: 'English',
    languageSwitchHref: '/en/'
  }
} as const;

export const germanProjectCopy = {
  'proof-of-pain': {
    thumbnailAlt: 'Szenenbild aus Proof of Pain',
    description: 'Ein kurzes, chaotisches Incremental-Game, in dem Schaden zu Gewinn wird.',
    referralLabel: 'Auf itch.io spielen',
    screenshots: [
      {
        alt: 'Szenenansicht aus Proof of Pain',
        caption: 'Du weichst Schaden nicht aus – du suchst ihn. Lass dich treffen, um dein Wachstum anzutreiben. Je mehr du leidest, desto stärker wirst du. Optimiere das Chaos und durchbrich den Kreislauf.'
      },
      {
        alt: 'Fortschrittssystem aus Proof of Pain',
        caption: 'Jeder Durchlauf ist kurz. Die Zahlen steigen schnell. Systeme stapeln sich. Was mit kleinen Gewinnen beginnt, eskaliert rasch zu absurd hohem Wachstum.'
      },
      {
        alt: 'Base-building aus Proof of Pain',
        caption: 'Platziere Geschütztürme, forme die Arena und lass das Chaos für dich arbeiten. Das richtige Setup lässt dich skalieren; das falsche hält dich gefangen.'
      }
    ]
  },
  sporeshade: {
    thumbnailAlt: 'Vorschaubild des Sporeshade-Prototyps',
    description: 'Ein Survivor-like über das Wachstum eines Myzelnetzwerks.',
    referralLabel: 'Auf itch.io spielen',
    screenshots: [
      {
        alt: 'Sporeshade-Titelbildschirm',
        caption: 'Eine Survivor-like, in dem du durch das Absorbieren von Pflanzenmaterial ein Myzelnetzwerk ausbreitest.'
      },
      {
        alt: 'Sporeshade-Game-Loop',
        caption: 'Nutze Upgrade-Stationen, um deine Fähigkeiten zu verbessern und dich schneller auszubreiten.'
      },
      {
        alt: 'Sporeshade-Polishing',
        caption: 'Wähle ein Level und versuche, die schnellste Zeit zu erreichen.'
      }
    ]
  },
  'if-trees-could-talk': {
    thumbnailAlt: 'Gameplay-Vorschaubild aus If Trees Could Talk',
    description: 'Dieses ruhige, nachdenkliche Erlebnis entstand über Zeit. Zwischen Dezember 2024 und Januar 2025 hinterließen Spieler:innen 542 Nachrichten. Heute bewahrt es diesen gemeinsamen Moment als Zeitkapsel.',
    referralLabel: 'Auf itch.io öffnen',
    screenshots: [
      {
        alt: 'Gameplay-Aufnahme aus If Trees Could Talk',
        caption: 'Eine ruhige Umgebung rahmt die anonymen Nachrichten ein, die Spieler:innen hinterlassen haben.'
      },
      {
        alt: 'Level-Layout aus If Trees Could Talk',
        caption: 'Kleine Interaktionen laden dazu ein, innezuhalten, zu lesen und nachzudenken.'
      },
      {
        alt: 'Interaktionsdurchgang aus If Trees Could Talk',
        caption: 'Das Erlebnis entfaltet sich langsam. Es ist eine Zeitkapsel, keine Herausforderung.'
      }
    ]
  },
  'bit-bomber': {
    thumbnailAlt: 'Vorschaubild von Bit Bomber',
    description: 'Ein Arcade-Spiel auf Google Play in einem angespannten 1-Bit-Universum. Während Sprengsätze vom Himmel regnen, weichst du ihnen aus und legst das Gelände unter deinen Füßen frei. Jeder vermiedene Sprengsatz enthüllt Fossilien und verborgene Truhen voller Artefakte.',
    referralLabel: 'Store-Seite öffnen',
    screenshots: [
      {
        alt: 'Screenshot aus Bit Bomber',
        caption: 'Suche in prozedural generierten Höhlen Schutz und weiche dem unaufhörlichen Bombenregen aus.'
      },
      {
        alt: 'Geländeenthüllung in Bit Bomber',
        caption: 'Kaufe neue Figuren und Fähigkeiten, um deine Überlebenschancen zu verbessern.'
      },
      {
        alt: 'Sammlungsbildschirm aus Bit Bomber',
        caption: 'Vergleiche deine Punktzahl mit anderen auf der globalen Bestenliste.'
      }
    ]
  }
} as const;
