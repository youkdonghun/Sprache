import fs from 'node:fs';
import path from 'node:path';

const root = path.resolve(import.meta.dirname, '..');
const source = path.join(root, 'language-packs', 'sources');
const output = path.join(root, 'apps', 'client', 'lib', 'src', 'data', 'elementary_english_content.dart');
const wiktionary = JSON.parse(fs.readFileSync(path.join(source, 'english-korean-wiktionary-subset.json'), 'utf8'));
const openDictionary = JSON.parse(fs.readFileSync(path.join(source, 'english-korean-open-dictionary-subset.json'), 'utf8'));
const tufs = JSON.parse(fs.readFileSync(path.join(root, 'language-packs', 'packs', 'sprache-en-tufs-core-2026-09.json'), 'utf8'));
const tufsGloss = new Map(tufs.items.map((item) => [item.term.toLowerCase(), item.meaning]));
const reviewedGlosses = JSON.parse(fs.readFileSync(path.join(source, 'english-toss-reviewed-glosses.json'), 'utf8'));
const curriculum = JSON.parse(fs.readFileSync(path.join(source, 'elementary-2022-recommended.json'), 'utf8'));
const curriculumGloss = {
  a: '하나의', above: '위에', act: '행동하다', against: '반대하여', answer: '대답', aunt: '이모·고모', bake: '굽다', ball: '공', bath: '목욕', beauty: '아름다움', bell: '종', below: '아래에', birth: '탄생', boat: '배', brave: '용감한', break: '깨뜨리다', bright: '밝은', build: '짓다', burn: '타다', call: '부르다', camp: '야영하다', cash: '현금', catch: '잡다', cheque: '수표', chicken: '닭', circle: '원', climb: '오르다', close: '닫다',
  aeroplane: '비행기', badminton: '배드민턴', carrot: '당근', colour: '색깔', cooky: '쿠키', crayon: '크레용', dialogue: '대화', doughnut: '도넛', favourite: '가장 좋아하는', grape: '포도', grey: '회색', marathon: '마라톤', maths: '수학', math: '수학', nope: '아니', nay: '아니', okey: '좋아', ok: '좋아', pants: '바지', programme: '프로그램', puppy: '강아지', quiz: '퀴즈', ribbon: '리본', scissors: '가위', spaghetti: '스파게티', spoon: '숟가락', third: '셋째', 'twenty-first': '스물한 번째', 'twenty-second': '스물두 번째', 'twenty-third': '스물세 번째', watermelon: '수박', wedding: '결혼식', yep: '응',
};
const supplementaryGloss = {
  goat: '염소', sheep: '양', snake: '뱀', corn: '옥수수', onion: '양파', pepper: '피망', blanket: '담요', candle: '양초', comb: '빗', glove: '장갑', glue: '풀', marker: '사인펜', nail: '손톱', refrigerator: '냉장고', ruler: '자', suitcase: '여행 가방', uniform: '교복', cabin: '오두막', cinema: '영화관', clinic: '병원', ocean: '바다', pond: '연못', theater: '극장', chess: '체스', angry: '화난', calm: '차분한', careful: '조심하는', curious: '호기심 많은', friendly: '친절한', funny: '재미있는', gentle: '온화한', hungry: '배고픈', lonely: '외로운', nervous: '긴장한', proud: '자랑스러운', smart: '똑똑한', bend: '구부리다', blow: '불다', clap: '박수 치다', copy: '따라 쓰다', count: '세다', feed: '먹이를 주다', fold: '접다', lift: '들어 올리다', pack: '짐을 싸다', pull: '당기다', roll: '굴리다', shout: '외치다', spell: '철자를 말하다', throw: '던지다', elbow: '팔꿈치', toe: '발가락', tongue: '혀', wing: '날개', fur: '털', shell: '껍데기', horn: '뿔', diamond: '마름모', square: '정사각형', carpenter: '목수', coach: '코치', driver: '운전사', farmer: '농부', judge: '판사', award: '상', badge: '배지', branch: '나뭇가지', broom: '빗자루', cage: '새장', calendar: '달력', cartoon: '만화', cashier: '계산원', ceiling: '천장', cell: '세포', chain: '사슬', crown: '왕관',
};
const editorialGloss = {
  hello: '안녕하세요', goodbye: '안녕히 가세요', please: '부탁해요', thanks: '고마워요', yes: '네', no: '아니요', name: '이름', friend: '친구', teacher: '선생님', student: '학생',
  mother: '어머니', father: '아버지', sister: '여자 형제', brother: '남자 형제', baby: '아기', parent: '부모', grandmother: '할머니', grandfather: '할아버지', son: '아들', daughter: '딸',
  school: '학교', book: '책', pen: '펜', pencil: '연필', desk: '책상', chair: '의자', bag: '가방', class: '수업', lesson: '수업', question: '질문',
  red: '빨간색', blue: '파란색', green: '초록색', yellow: '노란색', black: '검은색', white: '흰색', pink: '분홍색', orange: '주황색', purple: '보라색', brown: '갈색',
  one: '하나', two: '둘', three: '셋', four: '넷', five: '다섯', six: '여섯', seven: '일곱', eight: '여덟', nine: '아홉', ten: '열',
  cat: '고양이', dog: '개', bird: '새', fish: '물고기', rabbit: '토끼', horse: '말', cow: '소', pig: '돼지', duck: '오리', bear: '곰',
  apple: '사과', banana: '바나나', bread: '빵', rice: '밥', egg: '달걀', milk: '우유', water: '물', juice: '주스', cake: '케이크', cheese: '치즈',
  head: '머리', eye: '눈', ear: '귀', nose: '코', mouth: '입', hand: '손', foot: '발', leg: '다리', arm: '팔', hair: '머리카락',
  house: '집', room: '방', door: '문', window: '창문', table: '탁자', bed: '침대', kitchen: '부엌', bathroom: '화장실', garden: '정원', light: '빛',
  sun: '태양', moon: '달', star: '별', sky: '하늘', cloud: '구름', rain: '비', snow: '눈', tree: '나무', flower: '꽃', river: '강',
  run: '달리다', walk: '걷다', jump: '뛰다', sit: '앉다', stand: '서다', read: '읽다', write: '쓰다', sing: '노래하다', dance: '춤추다', play: '놀다',
  morning: '아침', afternoon: '오후', evening: '저녁', night: '밤', today: '오늘', tomorrow: '내일', yesterday: '어제', week: '주', month: '달', year: '해',
};
const supplementaryCandidates = `
  ant bee butterfly dolphin elephant fox frog giraffe goat kangaroo lion monkey mouse owl panda penguin shark sheep snake squirrel tiger turtle whale wolf zebra
  avocado bean berry broccoli cabbage candy cherry coconut corn cucumber garlic hamburger honey kiwi lemon lettuce mango mushroom noodle onion peach pear pepper pineapple pizza potato pumpkin sandwich strawberry sugar tomato vegetable yogurt
  apron backpack basket blanket bottle bowl box brush bucket button camera candle clock coin comb cup curtain cushion doll drum envelope eraser fork glasses glove glue guitar hammer hat helmet jacket key kite lamp laptop marker mirror mug nail notebook paper plate pocket radio refrigerator ruler shelf shirt shoe sock sofa spoon suitcase telephone toothbrush towel toy umbrella uniform violin wallet watch
  airport apartment bakery bank beach bridge bus cabin cafe castle cave church cinema clinic desert farm forest hill hospital hotel island lake library market mountain museum ocean office park playground pond restaurant road station store street supermarket theater village waterfall zoo
  baseball basketball bicycle bowling camping chess climbing cooking cycling drawing fishing football golf hiking hockey jogging karate painting skating skiing soccer swimming tennis volleyball wrestling
  angry bored brave calm careful clever curious excited friendly funny gentle happy honest hungry kind lazy lonely nervous proud quiet sad scared shy sleepy smart surprised thirsty tired worried
  bake bend bite blow borrow break build carry catch clap clean climb close collect color cook copy count cover cry cut draw dream drink drive drop eat fall feed fix fly fold grow hang hide hug hurry kick knock laugh learn lift listen look love make mix move open pack paint pick plant point pull push ride roll save sell send shake shout smile spell stop study swim teach throw touch travel try turn visit wait wake wash win wish
  ankle back beard belly chin elbow eyebrow finger knee neck shoulder stomach thumb toe tongue tooth wing tail fur feather shell beak horn
  autumn spring summer winter birthday breakfast dinner lunch holiday picnic party gift present surprise trip vacation
  circle diamond heart oval rectangle square triangle east north south west left right inside outside upstairs downstairs
  artist astronaut athlete baker barber carpenter chef coach dentist doctor driver farmer firefighter judge nurse pilot police scientist singer soldier waiter writer
  album album alphabet angel animal answer aquarium art astronaut award badge balloon band banana battery bell belt bicycle blanket board boat bone boot border bowl bracelet branch brick broom bubble building bus butter cage calendar candy captain card carpet cartoon cashier ceiling cell center chain cheese cherry chocolate city cloud coat coffee computer cookie country cousin cow crab crown crystal customer dinosaur dish dollar drawing dress ear earth electricity engine exercise factory family fence field flag floor flour food frame fruit game gasoline gate ghost glass globe gold grass ground ground guitar hair hall hand handle homework horse hour ice idea ink internet jar jeans job joke journey joy king ladder lady leaf letter life lip lock machine magic magnet mail map meal medicine meeting metal milk money music nest net newspaper note oil orange oven package page pair palace pan party pasta path patient peace pencil piano picture pie pillow plane planet plastic pocket poem pool popcorn post prince princess prize puzzle queen rabbit rainbow raincoat recipe red robot rock rocket roof rope rose rubber sail salad salt sand scarf school science sea seed sheep ship shopping show silver sink skirt sleep snowman soap soup space spider sport stairs stamp stone storm story sun sweater table taxi tea test ticket tie time toilet tomato tool top tower train tree truck umbrella uncle van vase vegetable video village voice wall window wind wing wire wizard woman wood wool yard yogurt
`.trim().split(/\s+/);

const themes = [
  ['인사와 사람', 'hello goodbye please thanks yes no name friend teacher student'],
  ['가족', 'mother father sister brother baby parent grandmother grandfather son daughter'],
  ['학교', 'school book pen pencil desk chair bag class lesson question'],
  ['색', 'red blue green yellow black white pink orange purple brown'],
  ['숫자', 'one two three four five six seven eight nine ten'],
  ['동물', 'cat dog bird fish rabbit horse cow pig duck bear'],
  ['음식', 'apple banana bread rice egg milk water juice cake cheese'],
  ['몸', 'head eye ear nose mouth hand foot leg arm hair'],
  ['집', 'house room door window table bed kitchen bathroom garden light'],
  ['자연', 'sun moon star sky cloud rain snow tree flower river'],
  ['움직임', 'run walk jump sit stand read write sing dance play'],
  ['시간', 'morning afternoon evening night today tomorrow yesterday week month year'],
];
const seed = themes.flatMap(([theme, words]) => words.split(' ').map((word) => ({ word, theme })));
if (seed.length !== 120 || new Set(seed.map((entry) => entry.word)).size !== 120) {
  throw new Error('The reviewed seed requires 120 unique words.');
}
if (seed.some(({ word }) => !editorialGloss[word])) throw new Error('Every seed needs an editorial gloss.');
const selected = [...seed];
const seen = new Set(seed.map((entry) => entry.word));
const unsuitableForElementary = new Set(['death', 'die', 'kill', 'war', 'wine']);
for (const word of curriculum.terms) {
  if (seen.has(word) || unsuitableForElementary.has(word)) continue;
  if (!(curriculumGloss[word] || editorialGloss[word] || reviewedGlosses[word] || tufsGloss.get(word) || openDictionary[word] || wiktionary[word])) throw new Error(`Missing curriculum gloss: ${word}`);
  seen.add(word);
  selected.push({ word, theme: '교육과정 권장' });
}
for (const word of supplementaryCandidates) {
  if (selected.length === 1000) break;
  if (seen.has(word)) continue;
  if (!(curriculumGloss[word] || reviewedGlosses[word] || tufsGloss.get(word) || openDictionary[word] || wiktionary[word])) continue;
  seen.add(word);
  selected.push({ word, theme: '보충 어휘' });
}
if (selected.length !== 1000) throw new Error(`Only ${selected.length} source-matched words`);

const fixedExamples = {
  sister: ['My sister likes music.', '내 여자 형제는 음악을 좋아해요.'],
  brother: ['My brother likes books.', '내 남자 형제는 책을 좋아해요.'],
  baby: ['The baby is sleeping.', '아기가 자고 있어요.'],
  parent: ['My parent is here.', '우리 부모님이 여기 계세요.'],
  son: ['Their son is kind.', '그들의 아들은 친절해요.'],
  daughter: ['Their daughter can sing.', '그들의 딸은 노래할 수 있어요.'],
  hello: ['Say hello to your friend.', '친구에게 인사해요.'],
  goodbye: ['Say goodbye to your teacher.', '선생님께 작별 인사를 해요.'],
  please: ['Please open the door.', '문을 열어 주세요.'],
  thanks: ['Thanks for your help.', '도와줘서 고마워요.'],
  yes: ['Yes, I can do it.', '네, 할 수 있어요.'],
  no: ['No, thank you.', '아니요, 괜찮아요.'],
  name: ['My name is Mina.', '내 이름은 미나예요.'],
  friend: ['She is my friend.', '그 아이는 내 친구예요.'],
  teacher: ['Our teacher is kind.', '우리 선생님은 친절해요.'],
  student: ['I am a student.', '나는 학생이에요.'],
  class: ['Our class starts now.', '우리 수업이 지금 시작해요.'],
  lesson: ['The lesson is fun.', '수업이 재미있어요.'],
  question: ['I have a question.', '질문이 있어요.'],
  fish: ['I see a fish.', '물고기 한 마리가 보여요.'],
  bear: ['I see a bear.', '곰 한 마리가 보여요.'],
  apple: ['This apple is red.', '이 사과는 빨간색이에요.'],
  banana: ['I like bananas.', '바나나를 좋아해요.'],
  egg: ['I eat an egg.', '달걀을 먹어요.'],
  rice: ['I eat rice.', '밥을 먹어요.'],
  milk: ['I drink milk.', '우유를 마셔요.'],
  water: ['I drink water.', '물을 마셔요.'],
  juice: ['I drink juice.', '주스를 마셔요.'],
  light: ['Turn on the light.', '불을 켜요.'],
  sun: ['The sun is bright.', '태양이 밝아요.'],
  moon: ['The moon is bright.', '달이 밝아요.'],
  rain: ['The rain is falling.', '비가 내려요.'],
  snow: ['The snow is white.', '눈이 하얘요.'],
  today: ['Today is sunny.', '오늘은 맑아요.'],
  tomorrow: ['See you tomorrow.', '내일 만나요.'],
  yesterday: ['I played yesterday.', '어제 놀았어요.'],
  week: ['See you next week.', '다음 주에 만나요.'],
  month: ['This month is busy.', '이번 달은 바빠요.'],
  year: ['This year is fun.', '올해는 재미있어요.'],
  run: ["Let's run!", '함께 달려요!'],
  walk: ["Let's walk!", '함께 걸어요!'],
  jump: ["Let's jump!", '함께 뛰어요!'],
  sit: ["Let's sit down.", '함께 앉아요.'],
  stand: ["Let's stand up.", '함께 일어서요.'],
  read: ["Let's read a book.", '함께 책을 읽어요.'],
  write: ["Let's write a word.", '함께 단어를 써요.'],
  sing: ["Let's sing a song.", '함께 노래해요.'],
  dance: ["Let's dance!", '함께 춤춰요!'],
  play: ["Let's play!", '함께 놀아요!'],
};
function particle(word, vowel, consonant) {
  const last = word.codePointAt(word.length - 1);
  return last >= 0xAC00 && last <= 0xD7A3 && (last - 0xAC00) % 28 !== 0 ? consonant : vowel;
}
function exampleFor(word, theme, gloss) {
  if (fixedExamples[word]) return fixedExamples[word];
  if (theme === '가족') return [`This is my ${word}.`, `이분은 내 ${gloss}${particle(gloss, '예요', '이에요')}.`];
  if (theme === '학교') return [`This is my ${word}.`, `이것은 내 ${gloss}${particle(gloss, '예요', '이에요')}.`];
  if (theme === '색') return [`I like ${word}.`, `${gloss}${particle(gloss, '를', '을')} 좋아해요.`];
  if (theme === '숫자') return [`I can count to ${word}.`, `${gloss}까지 셀 수 있어요.`];
  if (theme === '동물') return [`I see a ${word}.`, `저기 ${gloss}${particle(gloss, '가', '이')} 보여요.`];
  if (theme === '음식') return [`I like ${word}.`, `${gloss}${particle(gloss, '를', '을')} 좋아해요.`];
  if (theme === '몸') return [`This is my ${word}.`, `이것은 내 ${gloss}${particle(gloss, '예요', '이에요')}.`];
  if (theme === '집') return [`This is our ${word}.`, `이것은 우리 ${gloss}${particle(gloss, '예요', '이에요')}.`];
  if (theme === '자연') return [`Look at the ${word}.`, `저 ${gloss}${particle(gloss, '를', '을')} 봐요.`];
  if (theme === '시간') return [`It is ${word} now.`, `지금은 ${gloss}${particle(gloss, '예요', '이에요')}.`];
  return ['', ''];
}

const q = (value) => JSON.stringify(value).replaceAll('$', '\\$');
const lines = [
  '// Generated by scripts/generate-elementary-english.mjs. Do not edit by hand.',
  '// First 120 themed words, then 2022 elementary curriculum starred forms, then reviewed supplementary words.',
  "import '../domain/language.dart';",
  "import '../domain/learning_item.dart';",
  "import '../domain/study_subject.dart';",
  '',
  "const _source = ContentSource(name: 'Sprache elementary English', license: 'CC-BY-SA-4.0', sourceVersion: '2022 curriculum appendix 3', contentVersion: 2, attribution: 'Gyeonggi Office of Education 2022 English curriculum; supplementary glosses from TUFS, Open English-Korean Dictionary and Korean Wiktionary');",
  'const elementaryEnglishRows = <(String, String, String, String, String)>[',
];
selected.forEach(({ word, theme }, index) => {
  const gloss = editorialGloss[word] || curriculumGloss[word] || supplementaryGloss[word] || reviewedGlosses[word] || tufsGloss.get(word) || wiktionary[word] || openDictionary[word];
  const simpleGloss = gloss.split(/[,;，]/)[0].replace(/^\([^)]*\)\s*/, '').trim();
  const [example, exampleTranslation] = index < 120 ? exampleFor(word, theme, simpleGloss) : ['', ''];
  lines.push(`  (${q(word)}, ${q(simpleGloss)}, ${q(theme)}, ${q(example)}, ${q(exampleTranslation)}),`);
});
lines.push(
  '];',
  'final elementaryEnglishContent = <LearningItem>[',
  '  for (final (index, row) in elementaryEnglishRows.indexed)',
  "    LearningItem(id: 'elementary-en-${(index + 1).toString().padLeft(4, '0')}', kind: LearningItemKind.word, learningLanguage: LanguageTag.english, subjectId: elementaryEnglishSubjectId, text: row.$1, translations: [row.$2], acceptedAnswers: [row.$2], example: row.$4.isEmpty ? null : row.$4, exampleTranslation: row.$5.isEmpty ? null : row.$5, tags: [row.$3, 'elementary-unit-${index < 120 ? index ~/ 10 : 12 + (index - 120) ~/ 40}'], level: index < 120 ? '기초' : '기초 확장', capabilities: const {ExerciseCapability.recognition, ExerciseCapability.production, ExerciseCapability.listening}, source: _source),",
  '];',
  '',
);
fs.writeFileSync(output, lines.join('\n'));
console.log(`Generated ${selected.length} items: ${output}`);
