import type { Project } from '../project';

const project: Project = {
  id: 'if-trees-could-talk',
  order: 30,
  title: 'If Trees Could Talk',
  thumbnail: {
    src: 'public\\images\\if-trees-could-talk\\thumbnail.png',
    alt: 'If Trees Could Talk gameplay thumbnail'
  },
  description:
    'This calm, reflective experience unfolded over time. Players posted 542 messages between December 2024 and January 2025. It now serves as a time capsule of that shared moment.',
  referral: {
    href: 'https://itsmawal.itch.io/if-trees-could-talk',
    label: 'Open on itch.io'
  },
  carouselDirection: 'horizontal',
  mediaAspectRatio: '15 / 9',
  screenshots: [
    { 
      src: 'public\\images\\if-trees-could-talk\\itct_1.png', 
      alt: 'If Trees Could Talk gameplay capture',
      caption: 'A quiet environment frames the anonymous messages players left behind.'
    },
    { 
      src: 'public\\images\\if-trees-could-talk\\itct_2.png', 
      alt: 'If Trees Could Talk level layout',
      caption: 'Small interactions invite players to pause, read, and reflect.'
    },
    { 
      src: 'public\\images\\if-trees-could-talk\\itct_3.png', 
      alt: 'If Trees Could Talk interaction pass',
      caption: 'The experience unfolds slowly, closer to a time capsule than a challenge.'
    }
  ]
};

export default project;
