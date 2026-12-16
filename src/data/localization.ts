export type Locale = 'en' | 'de';

export const siteCopy = {
  en: {
    title: 'Martin Waletzko | Game Systems Engineer',
    description:
      'Portfolio of Martin Waletzko (martinwltzko): game systems, simulation, procedural worlds and tools. Solo games on itch.io and Google Play, and a custom Rust engine.',
    aboutLabel: 'About Martin Waletzko',
    portraitAlt: 'Martin sitting on a cliff edge against the sky',
    role: 'Game Systems Engineer',
    introduction:
      'I build the systems underneath games: simulation, procedural worlds, economies and the tools around them. I come from physics and have made games for itch.io and Google Play, my own engine and a full-stack web app.',
    socialLabel: 'Social links',
    physicsInstructions: 'hold left click to draw.\nright click to spawn cubes.',
    projectsTitle: 'Games and engine',
    appsTitle: 'Web apps',
    viewProject: 'Read more',
    earlierTitle: 'Earlier jam games',
    earlierNote: 'Made in a team of two. I wrote the code and shared the modelling.',
    aboutTitle: 'About',
    skillsTitle: 'What I work with',
    contactTitle: "Let's talk",
    cvLabel: 'CV (PDF)',
    contactText: 'I am looking for a role in game development or software engineering, and I am open to working anywhere in Europe.',
    back: 'All projects',
    roleLabel: 'Role',
    periodLabel: 'When',
    stackLabel: 'Built with',
    resultLabel: 'Result',
    creditsTitle: 'Credits',
    linksLabel: 'Project links',
    nextProject: 'Next project'
  },
  de: {
    title: 'Martin Waletzko | Game Systems Engineer',
    description:
      'Portfolio von Martin Waletzko (martinwltzko): Spielsysteme, Simulation, prozedurale Welten und Tools. Eigene Spiele auf itch.io und Google Play und eine eigene Engine in Rust.',
    aboutLabel: 'Über Martin Waletzko',
    portraitAlt: 'Martin sitzt an einer Felskante vor dem Himmel',
    role: 'Game Systems Engineer',
    introduction:
      'Ich baue die Systeme unter der Oberfläche von Spielen: Simulation, prozedurale Welten, Spielökonomien und die Werkzeuge dazu. Ich komme aus der Physik und habe Spiele für itch.io und Google Play, eine eigene Engine und eine Full-Stack-Web-App entwickelt.',
    socialLabel: 'Social-Links',
    physicsInstructions: 'linke maustaste halten zum zeichnen.\nrechte maustaste für würfel.',
    projectsTitle: 'Spiele und Engine',
    appsTitle: 'Web-Apps',
    viewProject: 'Mehr lesen',
    earlierTitle: 'Frühere Jam-Spiele',
    earlierNote: 'Entstanden im Zweierteam. Der Code ist von mir, die Modelle haben wir uns geteilt.',
    aboutTitle: 'Über mich',
    skillsTitle: 'Womit ich arbeite',
    contactTitle: 'Schreib mir',
    cvLabel: 'Lebenslauf (PDF)',
    contactText: 'Ich suche eine Stelle in der Spiele- oder Softwareentwicklung, gerne auch im europäischen Ausland.',
    back: 'Alle Projekte',
    roleLabel: 'Rolle',
    periodLabel: 'Zeitraum',
    stackLabel: 'Technik',
    resultLabel: 'Ergebnis',
    creditsTitle: 'Credits',
    linksLabel: 'Links zum Projekt',
    nextProject: 'Nächstes Projekt'
  }
} as const;

export const about = {
  en: [
    'I study physics at RWTH Aachen University and expect to finish my B.Sc. in spring 2027. For my bachelor thesis, graded 1.0, I developed attacks that fool the neural networks used to identify particle jets in the CMS experiment at CERN.',
    'I have been making games on the side since 2018. I like the part where a design idea has to become a system that holds up: rules that combine, numbers that balance, and code that stays fast enough.'
  ],
  de: [
    'Ich studiere Physik an der RWTH Aachen und schließe den Bachelor voraussichtlich im Frühjahr 2027 ab. In meiner Bachelorarbeit (Note 1,0) habe ich Angriffe entwickelt, die neuronale Netze täuschen. Diese Netze erkennen im CMS-Experiment am CERN Teilchenjets.',
    'Spiele entwickle ich nebenher seit 2018. Am meisten reizt mich der Punkt, an dem aus einer Spielidee ein System werden muss, das trägt: Regeln, die sich kombinieren, Zahlen, die aufgehen, und Code, der schnell genug bleibt.'
  ]
} as const;

export const skills = {
  en: [
    ['Games', 'Unity, C#, Burst and Jobs, shaders, FMOD'],
    ['Engine', 'Rust, wgpu, WebGPU, MonoGame'],
    ['Web', 'Flutter, Django REST, PostgreSQL, Docker, Nginx, Linux'],
    ['Other', 'Python, Java, C++, deep learning, AI-directed development']
  ],
  de: [
    ['Spiele', 'Unity, C#, Burst und Jobs, Shader, FMOD'],
    ['Engine', 'Rust, wgpu, WebGPU, MonoGame'],
    ['Web', 'Flutter, Django REST, PostgreSQL, Docker, Nginx, Linux'],
    ['Weiteres', 'Python, Java, C++, Deep Learning, Entwicklung mit KI-Agenten']
  ]
} as const;

export const earlierGames = [
  {
    title: 'Incontinuity',
    href: 'https://sqidd.itch.io/incontinuity',
    meta: 'GMTK Game Jam 2021',
    text: {
      en: 'Spot the difference, but between two connected 3D worlds. Made in 48 hours.',
      de: 'Ein Fehlersuchbild zwischen zwei verbundenen 3D-Welten, entstanden in 48 Stunden.'
    }
  },
  {
    title: 'Finding: Dwight',
    href: 'https://sqidd.itch.io/finding-dwight',
    meta: 'Scream Jam 2020',
    text: {
      en: 'Horror in an abandoned mine. Every step in the dark costs you sanity, so you move from lamp to lamp.',
      de: 'Horror in einer verlassenen Mine. Jeder Schritt im Dunkeln kostet Verstand, also hangelst du dich von Lampe zu Lampe.'
    }
  },
  {
    title: 'Crowded Street',
    href: 'https://martinwltzko.itch.io/crowded-street',
    meta: 'Brackeys Jam 2020.2',
    text: {
      en: 'Your car will not stop. Click pedestrians to rewind them out of its way.',
      de: 'Dein Auto hält nicht an. Per Klick spulst du Passanten zurück und damit aus dem Weg.'
    }
  }
] as const;
