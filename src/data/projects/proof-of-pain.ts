import type { Project } from '../project';

const project: Project = {
  id: 'proof-of-pain',
  order: 10,
  title: 'Proof of Pain',
  thumbnail: {
    src: 'public\\images\\proof-of-pain\\thumbnail.png',
    alt: 'Proof of Pain scene thumbnail'
  },
  description:
    'A short chaotic incremental game about turning damage into profit.',
  referral: {
    href: 'https://itsmawal.itch.io/proof-of-pain',
    label: 'Play on itch.io'
  },
  carouselDirection: 'horizontal',
  mediaAspectRatio: '77 / 50',
  screenshots: [
    { 
      src: 'public/images/proof-of-pain/ProofOfPain_1.gif',
      alt: 'Proof of Pain scene view',
      caption: 'You are not avoiding damage; you are seeking it. Get hit to fuel your growth. The more you suffer, the stronger you become. Optimize the chaos and break the loop.'
    },
    { 
      src: 'public/images/proof-of-pain/ProofOfPain_2.gif',
      alt: 'Proof of Pain character moment',
      caption: 'Each run is short. Numbers climb fast. Systems stack. What starts as small gains quickly spirals into ridiculous growth.'
    },
    { 
      src: 'public/images/proof-of-pain/ProofOfPain_3.gif',
      alt: 'Proof of Pain lighting pass',
      caption: 'Place turrets, shape the arena, and let the chaos work for you. The right setup lets you scale. The wrong one traps you.'
    }
  ]
};

export default project;
