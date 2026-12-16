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
    en: 'A private feed for birthdays and other occasions. Guests scan a QR code and swipe through photos and videos.',
    de: 'Ein privater Feed für Geburtstage und andere Anlässe. Gäste scannen einen QR-Code und wischen durch Fotos und Videos.'
  },
  highlight: {
    en: 'Flutter and Django, running on a Raspberry Pi.',
    de: 'Flutter und Django, betrieben auf einem Raspberry Pi.'
  },
  role: { en: 'Solo: product, architecture and operations', de: 'Allein: Produkt, Architektur und Betrieb' },
  period: { en: 'Since August 2026', de: 'Seit August 2026' },
  stack: ['Flutter', 'Django', 'Docker', 'Nginx', 'Cloudflare R2'],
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
        en: [
          'This stream runs from my first jam game in 2018 to today. Scan the code with your phone or click it. You can skip the name by swiping up.'
        ],
        de: [
          'Dieser Stream reicht von meinem ersten Jam-Spiel 2018 bis heute. Scann den Code mit dem Handy oder klick ihn an. Die Frage nach dem Namen kannst du nach oben wegwischen.'
        ]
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
      title: { en: 'Guests need no account', de: 'Gäste brauchen kein Konto' },
      body: {
        en: [
          'Nobody signs up for an app at a birthday party. The QR code carries a random key, and the server exchanges it for a short session. I knew that pattern from If Trees Could Talk. Guests can watch right away, and leave hearts and comments once they enter a name.'
        ],
        de: [
          'Auf einem Geburtstag meldet sich niemand für eine App an. Der QR-Code enthält einen zufälligen Schlüssel, den der Server gegen eine kurze Sitzung tauscht. Das Muster kannte ich aus If Trees Could Talk. Gäste können sofort zusehen und mit einem Namen auch Herzen und Kommentare dalassen.'
        ]
      }
    },
    {
      title: { en: 'Tools I can review', de: 'Technik, die ich prüfen kann' },
      body: {
        en: [
          'I built Lifestream with AI agents and chose the tools so that I could check their work myself: Flutter, which I had taught myself earlier, and the Django, Docker and Nginx setup I knew from If Trees Could Talk.',
          'Videos are compressed in a queue and delivered through Cloudflare with links that expire. That keeps the load low enough for a Raspberry Pi.'
        ],
        de: [
          'Lifestream habe ich mit KI-Agenten gebaut und die Technik so gewählt, dass ich ihre Arbeit selbst prüfen kann: Flutter, das ich mir vorher beigebracht hatte, und Django mit Docker und Nginx, wie ich es aus If Trees Could Talk kannte.',
          'Videos werden in einer Warteschlange verkleinert und über Cloudflare mit ablaufenden Links ausgeliefert. So reicht ein Raspberry Pi als Server.'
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
