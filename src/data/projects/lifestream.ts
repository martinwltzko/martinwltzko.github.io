import type { Project } from '../project';

const portfolioStream = 'https://lifestream.fun/join/tw_6J3fK4YYJE07Wg1qWpWwmsFTNqTC8rvb2EHnaopg';

const project: Project = {
  id: 'lifestream',
  order: 100,
  category: 'app',
  title: 'Lifestream',
  thumbnail: {
    src: 'media/lifestream/thumbnail.webp',
    alt: { en: 'Three posts from a Lifestream feed', de: 'Drei Beiträge aus einem Lifestream-Feed' }
  },
  pitch: {
    en: 'A full-stack web app for private memory feeds. Guests scan a QR code and swipe, hosts run everything from a dashboard.',
    de: 'Eine Full-Stack-Web-App für private Erinnerungsfeeds. Gäste scannen einen QR-Code und wischen, Gastgeber steuern alles in einem Dashboard.'
  },
  highlight: {
    en: 'Runs on a Raspberry Pi 3B that hands video encoding to stronger computers.',
    de: 'Läuft auf einem Raspberry Pi 3B, der das Videoencoding an stärkere Rechner abgibt.'
  },
  role: { en: 'Solo: product, architecture and operations', de: 'Allein: Produkt, Architektur und Betrieb' },
  period: { en: 'Since August 2026', de: 'Seit August 2026' },
  stack: ['Flutter', 'Django', 'Rust', 'Docker', 'Nginx', 'Cloudflare R2', 'GitHub Actions'],
  hero: {
    src: 'media/lifestream/hero.webp',
    size: [1600, 1000],
    alt: {
      en: 'Three phone screens with posts about Sporeshade, If Trees Could Talk and Bit Bomber',
      de: 'Drei Handyansichten mit Beiträgen zu Sporeshade, If Trees Could Talk und Bit Bomber'
    },
    caption: { en: 'My own games as a Lifestream.', de: 'Meine eigenen Spiele als Lifestream.' }
  },
  sections: [
    {
      title: { en: 'See my games as a feed', de: 'Meine Spiele als Feed' },
      body: {
        en: ['This stream runs from my first jam game in 2018 to today. Scan the code with your phone or click it.'],
        de: ['Dieser Stream reicht von meinem ersten Jam-Spiel 2018 bis heute. Scann den Code mit dem Handy oder klick ihn an.']
      },
      qrCode: {
        href: portfolioStream,
        image: {
          src: 'media/lifestream/qr-code.webp',
          size: [840, 1020],
          alt: { en: 'QR code: open the portfolio stream', de: 'QR-Code: Portfolio-Stream öffnen' }
        }
      }
    },
    {
      title: { en: 'A dashboard for hosts', de: 'Ein Dashboard für Gastgeber' },
      body: {
        en: [
          'Hosts should not need me. They upload photos and videos, drag them into order and design the QR code above as a print-ready card. Switching off likes or comments takes two clicks.'
        ],
        de: [
          'Gastgeber sollen mich nicht brauchen. Sie laden Fotos und Videos hoch, ziehen sie in die richtige Reihenfolge und gestalten den QR-Code von oben als druckfertige Karte. Likes oder Kommentare auszuschalten dauert zwei Klicks.'
        ]
      },
      media: [
        {
          src: 'media/lifestream/dashboard.webp',
          size: [1200, 1014],
          alt: {
            en: 'Event page with QR code and switches for likes and comments',
            de: 'Event-Seite mit QR-Code und Schaltern für Likes und Kommentare'
          },
          caption: { en: 'Invitation and settings of an event.', de: 'Einladung und Einstellungen eines Events.' }
        },
        {
          src: 'media/lifestream/feed-editor.webp',
          size: [1200, 1014],
          alt: {
            en: 'Feed editor with a live preview, an upload area and a sortable list',
            de: 'Feed-Editor mit Live-Vorschau, Upload-Fläche und sortierbarer Liste'
          },
          caption: { en: 'The feed editor with its live preview.', de: 'Der Feed-Editor mit Live-Vorschau.' }
        }
      ],
      mediaLayout: 'pair'
    },
    {
      title: { en: 'A server that does not encode', de: 'Ein Server, der nicht encodieren muss' },
      body: {
        en: [
          'The server is a Raspberry Pi 3B, and its CPU is too weak for video encoding. So I moved encoding into a service of its own. It stores nothing and can run on several computers, on Windows as a small Rust program. For every file the Pi picks the first free one from a priority list. If the connection drops, the next one takes over, and the Pi itself is the last resort.',
          'New hosts need my approval. That keeps load and cost predictable.'
        ],
        de: [
          'Der Server ist ein Raspberry Pi 3B, und dessen CPU ist für Videoencoding zu schwach. Deshalb habe ich das Encoding in einen eigenen Dienst ausgelagert. Er speichert nichts und kann auf mehreren Rechnern laufen, unter Windows als kleines Rust-Programm. Für jede Datei nimmt der Pi den ersten freien aus einer Prioritätsliste. Bricht die Verbindung ab, übernimmt der nächste, zur Not der Pi selbst.',
          'Neue Gastgeber brauchen meine Freigabe. So bleiben Last und Kosten planbar.'
        ]
      },
      diagram: 'encoding-route'
    },
    {
      title: { en: 'Guests need no account', de: 'Gäste brauchen kein Konto' },
      body: {
        en: [
          'Nobody signs up for an app at a birthday party. The QR code carries a random key, and the server exchanges it for a short session. I knew that pattern from If Trees Could Talk.'
        ],
        de: [
          'Auf einem Geburtstag meldet sich niemand für eine App an. Der QR-Code enthält einen zufälligen Schlüssel, den der Server gegen eine kurze Sitzung tauscht. Das Muster kannte ich aus If Trees Could Talk.'
        ]
      }
    },
    {
      title: { en: 'Tools I can review', de: 'Technik, die ich prüfen kann' },
      body: {
        en: [
          'I built Lifestream with AI agents and chose the tools so that I could check their work myself: Flutter, which I had taught myself earlier, and the Django, Docker and Nginx setup I knew from If Trees Could Talk. Every release has to pass the automated tests before it deploys itself to the Pi.'
        ],
        de: [
          'Lifestream habe ich mit KI-Agenten gebaut und die Technik so gewählt, dass ich ihre Arbeit selbst prüfen kann: Flutter, das ich mir vorher beigebracht hatte, und Django mit Docker und Nginx, wie ich es aus If Trees Could Talk kannte. Jede neue Version muss die automatischen Tests bestehen, bevor sie sich selbst auf den Pi ausrollt.'
        ]
      }
    }
  ],
  credits: {
    en: 'Idea, product and architecture by me. The code was written together with AI agents.',
    de: 'Idee, Produkt und Architektur stammen von mir. Der Code entstand zusammen mit KI-Agenten.'
  },
  links: [{ href: portfolioStream, label: { en: 'Open the stream', de: 'Stream öffnen' } }]
};

export default project;
