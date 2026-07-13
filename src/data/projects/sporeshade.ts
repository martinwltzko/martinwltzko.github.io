import type { Project } from '../project';

const project: Project = {
  id: 'sporeshade',
  order: 20,
  title: 'Sporeshade',
  thumbnail: {
    src: 'public\\images\\sporeshade\\thumbnail.png',
    alt: 'Sporeshade prototype thumbnail'
  },
  description:
    'A survivor-like game focused on growing a mycelium network.',
  referral: {
    href: 'https://itsmawal.itch.io/sporeshade',
    label: 'Play on itch.io'
  },
  carouselDirection: 'horizontal',
  mediaAspectRatio: '70 / 48',
  screenshots: [
    {
      src: 'public\\images\\sporeshade\\sporeshade_1.gif',
      alt: 'Sporeshade title screen',
      caption: 'A survivor-like arena built around spreading a mycelium network by absorbing plant matter.'
    },
    {
      src: 'public\\images\\sporeshade\\sporeshade_2.gif',
      alt: 'Sporeshade gameplay loop',
      caption: 'Use upgrade stations to enhance your abilities and spread faster.'
    },
    {
      src: 'public\\images\\sporeshade\\sporeshade_3.gif',
      alt: 'Sporeshade polish pass',
      caption: 'Choose a level and try to set the fastest time.'
    }
  ]
};

export default project;
