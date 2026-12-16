import type { Project } from '../project';

const project: Project = {
  id: 'if-trees-could-talk',
  order: 30,
  title: 'If Trees Could Talk',
  thumbnail: {
    src: 'images/if-trees-could-talk/thumbnail.png',
    alt: { en: 'If Trees Could Talk title image', de: 'Titelbild von If Trees Could Talk' }
  },
  pitch: {
    en: 'An online game where strangers leave anonymous notes for each other in a shared forest.',
    de: 'Ein Online-Spiel, in dem Fremde einander anonyme Nachrichten in einem gemeinsamen Wald hinterlassen.'
  },
  highlight: {
    en: 'Client, backend and servers, built alone in three weeks.',
    de: 'Client, Backend und Server, allein gebaut in drei Wochen.'
  },
  result: {
    en: '#9 of 506 in Innovation, GitHub Game Off 2024',
    de: 'Platz 9 von 506 in Innovation, GitHub Game Off 2024'
  },
  role: { en: 'Solo: design, client, backend and deployment', de: 'Allein: Design, Client, Backend und Deployment' },
  period: { en: 'November 2024, 3 weeks', de: 'November 2024, 3 Wochen' },
  stack: ['Unity 6', 'C#', 'Django REST', 'PostgreSQL', 'Docker', 'Nginx', 'FMOD'],
  hero: {
    src: 'media/if-trees-could-talk/hero.webp',
    size: [1600, 900],
    alt: { en: 'A quiet forest scene with notes left by players', de: 'Eine ruhige Waldszene mit Nachrichten von Spielern' },
    caption: {
      en: 'Players left 542 notes between December 2024 and January 2025.',
      de: 'Zwischen Dezember 2024 und Januar 2025 entstanden 542 Nachrichten.'
    }
  },
  sections: [
    {
      title: { en: 'Notes as building material', de: 'Nachrichten als Baumaterial' },
      body: {
        en: [
          'A note stores its position in the world and the direction of the surface it sticks to. You can therefore place one on a trunk, a rock or another note. I expected secrets and small confessions. Players also built a ramp out of notes to reach places I had not planned for.'
        ],
        de: [
          'Eine Nachricht speichert ihre Position in der Welt und die Ausrichtung der Fläche, an der sie klebt. So haftet sie an einem Stamm, einem Felsen oder einer anderen Nachricht. Erwartet hatte ich Geheimnisse und kleine Geständnisse. Die Spieler bauten aus den Zetteln zusätzlich eine Rampe, um an Orte zu kommen, die ich nicht vorgesehen hatte.'
        ]
      },
      media: [
        {
          src: 'images/if-trees-could-talk/itct_2.png',
          alt: { en: 'Scene from If Trees Could Talk', de: 'Szene aus If Trees Could Talk' }
        },
        {
          src: 'images/if-trees-could-talk/itct_3.png',
          alt: { en: 'Another scene from If Trees Could Talk', de: 'Weitere Szene aus If Trees Could Talk' }
        }
      ],
      mediaLayout: 'pair'
    },
    {
      title: { en: 'Online without an account', de: 'Online ohne Konto' },
      body: {
        en: [
          'A login screen would have killed the mood, so there is none. The game signs you in anonymously through Unity and exchanges that identity for a token on my own server. The server checks every note, and only its author can edit it.',
          'The backend is a Django REST API with PostgreSQL, running in Docker behind Nginx on a server I managed myself.'
        ],
        de: [
          'Ein Login hätte die Stimmung zerstört, deshalb gibt es keinen. Das Spiel meldet dich über Unity anonym an und tauscht diese Identität auf meinem Server gegen ein Token. Der Server prüft jede Nachricht, und nur wer sie geschrieben hat, kann sie ändern.',
          'Das Backend ist eine Django-REST-API mit PostgreSQL. Es lief in Docker hinter Nginx auf einem selbst verwalteten Server.'
        ]
      }
    },
    {
      title: { en: 'What I would do differently', de: 'Was ich heute anders machen würde' },
      body: {
        en: [
          'The idea carried the game, but there was not enough to do in it. I would build real goals around the notes, for the next minute as well as the next session, and spend more time on animation.'
        ],
        de: [
          'Die Idee trug das Spiel, aber es gab zu wenig zu tun. Heute würde ich echte Ziele um die Nachrichten herum bauen, für die nächste Minute genauso wie für die nächste Sitzung, und mehr Zeit in Animationen stecken.'
        ]
      }
    }
  ],
  credits: {
    en: 'Design, client and backend by me. The servers are offline, and the game now runs as a time capsule with the original notes. Some infrastructure code (event bus, service locator, dependency injection, player movement) follows tutorials by git-amend.',
    de: 'Design, Client und Backend stammen von mir. Die Server sind abgeschaltet, das Spiel läuft heute als Zeitkapsel mit den originalen Nachrichten. Teile der Infrastruktur (Event Bus, Service Locator, Dependency Injection, Spielerbewegung) folgen Tutorials von git-amend.'
  },
  links: [
    { href: 'https://martinwltzko.itch.io/if-trees-could-talk', label: { en: 'Open on itch.io', de: 'Auf itch.io öffnen' } },
    { href: 'https://github.com/martinwltzko/If-Trees-Could-Talk', label: { en: 'Source on GitHub', de: 'Quellcode auf GitHub' } },
    { href: 'https://itch.io/jam/game-off-2024/rate/3148425', label: { en: 'Jam results', de: 'Jam-Ergebnis' } }
  ]
};

export default project;
