// Builds the public CV (public/cv/*.pdf) with headless Edge: npm run cv
// Public on purpose: no phone number, no private mail, no address.
import { execFileSync } from 'node:child_process';
import { existsSync, mkdtempSync, readFileSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { setTimeout as sleep } from 'node:timers/promises';
import { pathToFileURL } from 'node:url';

const site = 'https://martinwltzko.com';
const thesisUrl = 'https://www.institut3a.physik.rwth-aachen.de/global/show_document.asp?id=aaaaaaaadfbdpkg';
const play = 'https://play.google.com/store/apps/details?id=com.martinwltzko.BitBomber';

const cv = {
  de: {
    title: 'Martin Waletzko, Lebenslauf',
    role: 'Softwareentwickler (Games / Full-Stack)',
    headings: ['Profil', 'Projekte', 'Forschungserfahrung', 'Ausbildung', 'Technische Kenntnisse', 'Sprachen'],
    profile:
      'Entwickler mit Physikhintergrund, der komplette Produkte baut: eine 2D-Engine in Rust, eine Full-Stack-Web-App im laufenden Betrieb und Spiele für Google Play und itch.io. Bachelorarbeit zu Adversarial Machine Learning mit Note 1,0. Ab Frühjahr 2027 offen für eine Vollzeitstelle oder eine Werkstudentenstelle neben dem Master.',
    projects: [
      ['PixelEngine', '2D-Engine', 'Rust · wgpu/WebGPU · C#', `${site}/de/projects/pixel-engine/`, [
        'Wassersimulation auf der GPU, Beleuchtung in Echtzeit, endlose prozedurale Welten; läuft auch im Browser.',
        'Umsetzung mit KI-Agenten nach schriftlichen Plänen und Abnahmekriterien; über 3.900 automatische Tests.'
      ]],
      ['Lifestream', 'Full-Stack-Web-App', 'Flutter · Django · Rust · Docker', `${site}/de/projects/lifestream/`, [
        'Private Foto- und Videofeeds, die Gäste per QR-Code ohne Konto öffnen, mit Dashboard für Gastgeber.',
        'Videoencoding vom Raspberry Pi in einen eigenen Dienst ausgelagert; fällt ein Rechner aus, übernimmt der nächste.',
        'Automatische Tests und Deployment mit GitHub Actions; entwickelt mit KI-Agenten.'
      ]],
      ['If Trees Could Talk', 'Online-Spiel', 'Unity · Django REST · PostgreSQL · Docker', `${site}/de/projects/if-trees-could-talk/`, [
        'Client, API und Server allein in drei Wochen gebaut; Spielende hinterließen 542 Nachrichten.',
        'Platz 9 von 506 in Innovation, GitHub Game Off 2024.'
      ]],
      ['Bit Bomber', 'Android-Spiel', 'Unity · C# · Google Play', `${play}&hl=de`, [
        'Seit 2023 allein entwickelt, veröffentlicht und betreut, in neun Sprachen und mit Online-Bestenlisten.'
      ]]
    ],
    thesis: ['Bachelorarbeit', 'Adversarial Machine Learning (Note 1,0)', 'RWTH Aachen / CMS-Experiment (CERN)', [
      '„A probabilistic approach for adversarial perturbation of integer-constraint features for Jet-Flavour Tagging Algorithms in the CMS Experiment“',
      'Probabilistische Angriffe auf Deep-Learning-Klassifikatoren für Jet-Flavour-Tagging entwickelt.',
      'Robustheit unter ganzzahligen Störungen auf CMS-Kollisionsdaten untersucht (Python, B-Hive).'
    ]],
    education: [
      ['B.Sc. Physik', 'RWTH Aachen University', '10.2019 – vsl. Frühjahr 2027', 'Bachelorarbeit mit Note 1,0; verbleibende Prüfungsleistungen in Theoretischer Physik.'],
      ['Informatikstudium', 'RWTH Aachen University', '10.2018 – 09.2019', 'Erstes Studienjahr abgeschlossen, dann Fachwechsel zu Physik.'],
      ['Abitur', '', '2018', 'Note 1,2; Schwerpunkte Mathematik und Deutsch.']
    ],
    skills: [
      ['Programmiersprachen', 'C#, Rust, Python, Dart, Java, C++'],
      ['Games & Grafik', 'Unity, Shader, Burst und Jobs, wgpu/WebGPU, FMOD, UI- und Leveldesign'],
      ['3D & Texturing', 'Blender (Modeling, Sculpting), Substance Painter'],
      ['Web & Betrieb', 'Flutter, Django REST, PostgreSQL, Docker, Nginx, Linux, Git, GitHub Actions, Cloudflare'],
      ['Machine Learning', 'B-Hive (Python), Adversarial Machine Learning']
    ],
    languages: 'Deutsch (Muttersprache), Englisch (C1), Polnisch (Hörverstehen)'
  },
  en: {
    title: 'Martin Waletzko, CV',
    role: 'Software Developer (Games / Full-Stack)',
    headings: ['Profile', 'Projects', 'Research', 'Education', 'Skills', 'Languages'],
    profile:
      'Developer with a physics background who builds complete products: a 2D engine in Rust, a full-stack web app in production, and games for Google Play and itch.io. Bachelor thesis in adversarial machine learning, graded 1.0 (best possible grade). From spring 2027 open to a full-time role, or a working student position alongside a master’s degree.',
    projects: [
      ['PixelEngine', '2D engine', 'Rust · wgpu/WebGPU · C#', `${site}/en/projects/pixel-engine/`, [
        'Water simulation on the GPU, real-time lighting and endless procedural worlds; runs on desktop and in the browser.',
        'Built with AI agents, directed through written plans and acceptance criteria; over 3,900 automated tests.'
      ]],
      ['Lifestream', 'full-stack web app', 'Flutter · Django · Rust · Docker', `${site}/en/projects/lifestream/`, [
        'Private photo and video feeds that guests open by QR code without an account, with a dashboard for hosts.',
        'Moved video encoding off the Raspberry Pi into a service of its own; if one computer fails, the next takes over.',
        'Automated tests and deployment with GitHub Actions; built with AI agents.'
      ]],
      ['If Trees Could Talk', 'online game', 'Unity · Django REST · PostgreSQL · Docker', `${site}/en/projects/if-trees-could-talk/`, [
        'Built client, API and server alone in three weeks; players left 542 notes.',
        '9th of 506 in Innovation, GitHub Game Off 2024.'
      ]],
      ['Bit Bomber', 'Android game', 'Unity · C# · Google Play', `${play}&hl=en`, [
        'Developed, published and maintained alone since 2023, in nine languages and with online leaderboards.'
      ]]
    ],
    thesis: ['Bachelor thesis', 'adversarial machine learning (grade 1.0)', 'RWTH Aachen / CMS experiment (CERN)', [
      '“A probabilistic approach for adversarial perturbation of integer-constraint features for Jet-Flavour Tagging Algorithms in the CMS Experiment”',
      'Developed probabilistic attacks on deep-learning classifiers for jet-flavour tagging, on CMS collision data.',
      'Studied robustness under integer-constrained perturbations on large datasets (Python, B-Hive).'
    ]],
    education: [
      ['B.Sc. Physics', 'RWTH Aachen University', '10/2019 – expected spring 2027', 'Thesis graded 1.0; remaining exams in theoretical physics.'],
      ['Computer science studies', 'RWTH Aachen University', '10/2018 – 09/2019', 'Completed the first year, then switched to physics.'],
      ['Abitur (university entrance qualification)', '', '2018', 'Grade 1.2; focus on mathematics and German.']
    ],
    skills: [
      ['Programming languages', 'C#, Rust, Python, Dart, Java, C++'],
      ['Games & graphics', 'Unity, shaders, Burst and Jobs, wgpu/WebGPU, FMOD, UI and level design'],
      ['3D & texturing', 'Blender (modelling, sculpting), Substance Painter'],
      ['Web & operations', 'Flutter, Django REST, PostgreSQL, Docker, Nginx, Linux, Git, GitHub Actions, Cloudflare'],
      ['Machine learning', 'B-Hive (Python), adversarial machine learning']
    ],
    languages: 'German (native), English (C1), Polish (listening comprehension)'
  }
};

const esc = (text) => text.replace(/&/g, '&amp;').replace(/</g, '&lt;');
const list = (items) => `<ul>${items.map((item) => `<li>${esc(item)}</li>`).join('')}</ul>`;
const link = (url, text) => `<a href="${esc(url)}">${esc(text)}</a>`;

function render(locale) {
  const c = cv[locale];
  const [profile, projects, research, education, skills, languages] = c.headings;
  const [thesis, topic, place, points] = c.thesis;

  return `<!doctype html><html lang="${locale}"><meta charset="utf-8"><title>${esc(c.title)}</title>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=IBM+Plex+Mono:wght@400;500&family=IBM+Plex+Sans:ital,wght@0,400;0,500;0,600;1,400&display=block">
<style>
@page { size: A4; margin: 13mm 16mm 12mm; }
* { box-sizing: border-box; margin: 0; padding: 0; }
body { color: #17191f; font: 9.4pt/1.42 'IBM Plex Sans', sans-serif; }
a { color: inherit; text-decoration: none; }
h1 { font-size: 21pt; font-weight: 600; line-height: 1.15; }
.role { font: 500 10pt/1.5 'IBM Plex Mono', monospace; }
.contact { margin-top: 1.5mm; color: #1554f0; font-weight: 500; }
.contact span { color: #8b909c; margin: 0 1.5mm; }
h2 { margin: 4.2mm 0 1.6mm; padding-bottom: .7mm; border-bottom: .3mm solid #c9d0dd; font-size: 11.5pt; font-weight: 600; }
.entry { margin-bottom: 2mm; break-inside: avoid; }
.head { display: flex; justify-content: space-between; gap: 4mm; }
.head small { color: #5a5f6b; font: 8pt/1.7 'IBM Plex Mono', monospace; white-space: nowrap; }
.head a { color: #1554f0; }
ul { padding-left: 4mm; }
li::marker { color: #8b909c; }
dl { display: grid; grid-template-columns: 41mm 1fr; row-gap: .5mm; }
dt, b { font-weight: 600; }
</style>
<h1>Martin Waletzko</h1>
<p class="role">${esc(c.role)}</p>
<p class="contact">${[
    link('mailto:hello@martinwltzko.com', 'hello@martinwltzko.com'),
    link(`${site}/${locale}/`, 'martinwltzko.com'),
    link('https://github.com/martinwltzko', 'github.com/martinwltzko'),
    link('https://martinwltzko.itch.io', 'martinwltzko.itch.io')
  ].join('<span>/</span>')}</p>
<h2>${profile}</h2><p>${esc(c.profile)}</p>
<h2>${projects}</h2>${c.projects
    .map(([name, kind, stack, url, items]) =>
      `<div class="entry"><div class="head"><p><b>${link(url, name)}</b>, ${esc(kind)}</p><small>${esc(stack)}</small></div>${list(items)}</div>`)
    .join('')}
<h2>${research}</h2><div class="entry"><div class="head"><p><b>${link(thesisUrl, thesis)}</b>, ${esc(topic)}</p><small>${esc(place)}</small></div>${list(points)}</div>
<h2>${education}</h2>${c.education
    .map(([name, school, time, note]) =>
      `<div class="entry"><div class="head"><p><b>${esc(name)}</b>${school ? `, ${esc(school)}` : ''}</p><small>${esc(time)}</small></div><p>${esc(note)}</p></div>`)
    .join('')}
<h2>${skills}</h2><dl>${c.skills.map(([area, items]) => `<dt>${esc(area)}</dt><dd>${esc(items)}</dd>`).join('')}</dl>
<h2>${languages}</h2><p>${esc(c.languages)}</p></html>`;
}

const edge = [
  'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',
  'C:/Program Files/Microsoft/Edge/Application/msedge.exe'
].find(existsSync);

if (!edge) throw new Error('Microsoft Edge not found.');

const work = mkdtempSync(join(tmpdir(), 'cv-'));

for (const locale of Object.keys(cv)) {
  const html = join(work, `${locale}.html`);
  const pdf = resolve(`public/cv/martin-waletzko-cv-${locale}.pdf`);

  writeFileSync(html, render(locale));
  rmSync(pdf, { force: true });
  execFileSync(edge, [
    '--headless=new',
    '--disable-gpu',
    '--no-pdf-header-footer',
    '--virtual-time-budget=10000',
    `--user-data-dir=${join(work, `profile-${locale}`)}`,
    `--print-to-pdf=${pdf}`,
    pathToFileURL(html).href
  ], { stdio: 'ignore', timeout: 60000 });

  // Edge can return before the file is written.
  for (let wait = 0; !existsSync(pdf) || statSync(pdf).size === 0; wait += 1) {
    if (wait === 60) throw new Error(`Edge did not write ${pdf}`);
    await sleep(500);
  }

  const pages = readFileSync(pdf, 'latin1').match(/\/Type\s*\/Page\b/g)?.length;

  if (pages !== 1) throw new Error(`${pdf} has ${pages} pages, it should fit on one.`);

  console.log(pdf);
}

try {
  rmSync(work, { recursive: true, force: true, maxRetries: 10, retryDelay: 300 });
} catch {
  // Edge may still hold its profile; the folder lives in the system temp directory.
}
