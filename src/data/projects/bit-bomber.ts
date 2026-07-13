import type { Project } from '../project';

const project: Project = {
  id: 'bit-bomber',
  order: 40,
  title: 'Bit Bomber',
  thumbnail: {
    src: 'public\\images\\bit-bomber\\thumbnail.png',
    alt: 'Bit Bomber thumbnail'
  },
  description:
    'An arcade game on Google Play set in a tense 1-bit universe. As explosives rain down from the sky, your mission is to skillfully dodge them, revealing the terrain beneath your feet. Each explosive you evade uncovers the world below, unveiling buried fossils and hidden chests brimming with artifacts.',
  referral: {
    href: 'https://play.google.com/store/apps/details?id=com.martinwltzko.BitBomber',
    label: 'Open store page'
  },
  carouselDirection: 'horizontal',
  mediaAspectRatio: '3 / 4',
  screenshots: [
    { 
      src: 'public\\images\\bit-bomber\\bb_1.png',
      alt: 'Bit Bomber gameplay screen',
      caption: 'Seek shelter in procedurally generated caves while dodging the relentless rain of explosives.'
    },
    { 
      src: 'public\\images\\bit-bomber\\bb_2.png',
      alt: 'Bit Bomber terrain reveal',
      caption: 'Purchase new characters and abilities to enhance your survival.'
    },
    { 
      src: 'public\\images\\bit-bomber\\bb_3.png',
      alt: 'Bit Bomber collection screen',
      caption: 'Compare your score with others on the global leaderboard.'
    }
  ]
};

export default project;
