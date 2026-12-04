// Builds the two family language packs and copies them into the app bundle.
//
//   node tool/build-family-packs.mjs          # write packs
//   node tool/build-family-packs.mjs --check  # fail if the files are stale
//
// - Kids picture words: written by the Sprache project (emoji + word + 뜻).
// - High school core words: NGSL 1.2 headwords (CC BY-SA 4.0) ordered by
//   NGSL-GR rank, with Korean meanings reused from the reviewed TOSS/TOEIC
//   packs in this repository.
import { readFile, writeFile } from 'node:fs/promises';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const packDir = join(root, 'language-packs', 'packs');
const sourceDir = join(root, 'language-packs', 'sources');
const assetDir = join(root, 'apps', 'client', 'assets', 'content');
const publishedAt = '2026-12-04T00:00:00Z';
const check = process.argv.includes('--check');

// [emoji, English, 한국어 뜻, 묶음]
const kidsWords = [
  ['🐶', 'dog', '개', '동물'], ['🐱', 'cat', '고양이', '동물'],
  ['🐰', 'rabbit', '토끼', '동물'], ['🐻', 'bear', '곰', '동물'],
  ['🦁', 'lion', '사자', '동물'], ['🐯', 'tiger', '호랑이', '동물'],
  ['🐘', 'elephant', '코끼리', '동물'], ['🐒', 'monkey', '원숭이', '동물'],
  ['🐷', 'pig', '돼지', '동물'], ['🐮', 'cow', '소', '동물'],
  ['🐴', 'horse', '말', '동물'], ['🐑', 'sheep', '양', '동물'],
  ['🐔', 'chicken', '닭', '동물'], ['🦆', 'duck', '오리', '동물'],
  ['🐸', 'frog', '개구리', '동물'], ['🐟', 'fish', '물고기', '동물'],
  ['🐦', 'bird', '새', '동물'], ['🐭', 'mouse', '쥐', '동물'],
  ['🐍', 'snake', '뱀', '동물'], ['🐢', 'turtle', '거북', '동물'],
  ['🦒', 'giraffe', '기린', '동물'], ['🐧', 'penguin', '펭귄', '동물'],
  ['🦋', 'butterfly', '나비', '동물'], ['🐝', 'bee', '벌', '동물'],
  ['🐜', 'ant', '개미', '동물'], ['🦊', 'fox', '여우', '동물'],
  ['🐼', 'panda', '판다', '동물'], ['🐳', 'whale', '고래', '동물'],
  ['🦈', 'shark', '상어', '동물'], ['🐙', 'octopus', '문어', '동물'],
  ['🍎', 'apple', '사과', '과일'], ['🍌', 'banana', '바나나', '과일'],
  ['🍇', 'grapes', '포도', '과일'], ['🍓', 'strawberry', '딸기', '과일'],
  ['🍊', 'orange', '오렌지', '과일'], ['🍉', 'watermelon', '수박', '과일'],
  ['🍑', 'peach', '복숭아', '과일'], ['🍋', 'lemon', '레몬', '과일'],
  ['🍒', 'cherry', '체리', '과일'], ['🍐', 'pear', '배', '과일'],
  ['🍍', 'pineapple', '파인애플', '과일'], ['🥕', 'carrot', '당근', '음식'],
  ['🍅', 'tomato', '토마토', '음식'], ['🥔', 'potato', '감자', '음식'],
  ['🌽', 'corn', '옥수수', '음식'], ['🍞', 'bread', '빵', '음식'],
  ['🍚', 'rice', '밥', '음식'], ['🥛', 'milk', '우유', '음식'],
  ['🥚', 'egg', '달걀', '음식'], ['🧀', 'cheese', '치즈', '음식'],
  ['🍕', 'pizza', '피자', '음식'], ['🍔', 'hamburger', '햄버거', '음식'],
  ['🍦', 'ice cream', '아이스크림', '음식'], ['🍰', 'cake', '케이크', '음식'],
  ['🍪', 'cookie', '쿠키', '음식'], ['🍬', 'candy', '사탕', '음식'],
  ['💧', 'water', '물', '음식'], ['🧃', 'juice', '주스', '음식'],
  ['🍜', 'noodles', '국수', '음식'], ['🍫', 'chocolate', '초콜릿', '음식'],
  ['🔴', 'red', '빨간색', '색깔'], ['🔵', 'blue', '파란색', '색깔'],
  ['💛', 'yellow', '노란색', '색깔'], ['💚', 'green', '초록색', '색깔'],
  ['💜', 'purple', '보라색', '색깔'], ['🖤', 'black', '검은색', '색깔'],
  ['🤍', 'white', '흰색', '색깔'], ['💗', 'pink', '분홍색', '색깔'],
  ['🟤', 'brown', '갈색', '색깔'],
  ['1️⃣', 'one', '하나, 1', '숫자'], ['2️⃣', 'two', '둘, 2', '숫자'],
  ['3️⃣', 'three', '셋, 3', '숫자'], ['4️⃣', 'four', '넷, 4', '숫자'],
  ['5️⃣', 'five', '다섯, 5', '숫자'], ['6️⃣', 'six', '여섯, 6', '숫자'],
  ['7️⃣', 'seven', '일곱, 7', '숫자'], ['8️⃣', 'eight', '여덟, 8', '숫자'],
  ['9️⃣', 'nine', '아홉, 9', '숫자'], ['🔟', 'ten', '열, 10', '숫자'],
  ['👀', 'eyes', '눈', '몸'], ['👂', 'ear', '귀', '몸'],
  ['👃', 'nose', '코', '몸'], ['👄', 'mouth', '입', '몸'],
  ['✋', 'hand', '손', '몸'], ['🦶', 'foot', '발', '몸'],
  ['🦷', 'tooth', '이, 이빨', '몸'], ['💪', 'arm', '팔', '몸'],
  ['🦵', 'leg', '다리', '몸'],
  ['👨', 'father', '아빠, 아버지', '가족'], ['👩', 'mother', '엄마, 어머니', '가족'],
  ['👦', 'brother', '형제, 오빠, 형, 남동생', '가족'],
  ['👧', 'sister', '자매, 언니, 누나, 여동생', '가족'],
  ['👶', 'baby', '아기', '가족'], ['👴', 'grandfather', '할아버지', '가족'],
  ['👵', 'grandmother', '할머니', '가족'], ['👨‍👩‍👧', 'family', '가족', '가족'],
  ['👩‍🏫', 'teacher', '선생님', '사람'], ['👫', 'friend', '친구', '사람'],
  ['👮', 'police officer', '경찰관', '사람'], ['👩‍⚕️', 'doctor', '의사', '사람'],
  ['🚗', 'car', '자동차', '탈것'], ['🚌', 'bus', '버스', '탈것'],
  ['🚲', 'bike', '자전거', '탈것'], ['🚂', 'train', '기차', '탈것'],
  ['✈️', 'airplane', '비행기', '탈것'], ['🚢', 'ship', '배', '탈것'],
  ['🚁', 'helicopter', '헬리콥터', '탈것'], ['🚀', 'rocket', '로켓', '탈것'],
  ['🚕', 'taxi', '택시', '탈것'], ['🚒', 'fire truck', '소방차', '탈것'],
  ['☀️', 'sun', '해, 태양', '자연'], ['🌙', 'moon', '달', '자연'],
  ['⭐', 'star', '별', '자연'], ['☁️', 'cloud', '구름', '자연'],
  ['🌧️', 'rain', '비', '자연'], ['❄️', 'snow', '눈', '자연'],
  ['🌈', 'rainbow', '무지개', '자연'], ['🌳', 'tree', '나무', '자연'],
  ['🌸', 'flower', '꽃', '자연'], ['🌊', 'sea', '바다', '자연'],
  ['⛰️', 'mountain', '산', '자연'], ['🔥', 'fire', '불', '자연'],
  ['🌬️', 'wind', '바람', '자연'], ['🍃', 'leaf', '나뭇잎', '자연'],
  ['🏠', 'house', '집', '집과 물건'], ['🚪', 'door', '문', '집과 물건'],
  ['🛏️', 'bed', '침대', '집과 물건'],
  ['🪑', 'chair', '의자', '집과 물건'], ['📺', 'TV', '텔레비전', '집과 물건'],
  ['📱', 'phone', '전화기, 휴대폰', '집과 물건'], ['⏰', 'clock', '시계', '집과 물건'],
  ['🔑', 'key', '열쇠', '집과 물건'], ['☂️', 'umbrella', '우산', '집과 물건'],
  ['🧸', 'teddy bear', '곰 인형', '장난감'], ['⚽', 'ball', '공', '장난감'],
  ['🎈', 'balloon', '풍선', '장난감'], ['🧩', 'puzzle', '퍼즐', '장난감'],
  ['🎁', 'gift', '선물', '장난감'], ['🥁', 'drum', '북', '장난감'],
  ['📚', 'book', '책', '학교'], ['✏️', 'pencil', '연필', '학교'],
  ['🖍️', 'crayon', '크레용', '학교'], ['✂️', 'scissors', '가위', '학교'],
  ['🎒', 'bag', '가방', '학교'], ['📏', 'ruler', '자', '학교'],
  ['🏫', 'school', '학교', '학교'], ['📝', 'note', '공책, 메모', '학교'],
  ['👕', 'shirt', '셔츠, 티셔츠', '옷'], ['👖', 'pants', '바지', '옷'],
  ['👗', 'dress', '원피스', '옷'], ['🧢', 'cap', '모자', '옷'],
  ['🧦', 'socks', '양말', '옷'], ['👟', 'shoes', '신발', '옷'],
  ['🧤', 'gloves', '장갑', '옷'], ['👓', 'glasses', '안경', '옷'],
  ['🏃', 'run', '달리다', '동작'], ['🚶', 'walk', '걷다', '동작'],
  ['🏊', 'swim', '수영하다', '동작'], ['💃', 'dance', '춤추다', '동작'],
  ['🎤', 'sing', '노래하다', '동작'], ['😴', 'sleep', '자다', '동작'],
  ['🍽️', 'eat', '먹다', '동작'], ['🥤', 'drink', '마시다', '동작'],
  ['📖', 'read', '읽다', '동작'], ['✍️', 'write', '쓰다', '동작'],
  ['🎨', 'draw', '그리다', '동작'],
  ['👏', 'clap', '손뼉 치다', '동작'], ['🧹', 'clean', '청소하다', '동작'],
  ['😊', 'happy', '행복한, 기쁜', '기분'], ['😢', 'sad', '슬픈', '기분'],
  ['😠', 'angry', '화난', '기분'], ['😨', 'scared', '무서운, 겁먹은', '기분'],
  ['😪', 'sleepy', '졸린', '기분'], ['🤒', 'sick', '아픈', '기분'],
  ['😋', 'hungry', '배고픈', '기분'], ['😲', 'surprised', '놀란', '기분'],
  ['🥵', 'hot', '더운, 뜨거운', '기분'], ['🥶', 'cold', '추운, 차가운', '기분'],
  ['⬆️', 'up', '위', '방향'], ['⬇️', 'down', '아래', '방향'],
  ['⬅️', 'left', '왼쪽', '방향'], ['➡️', 'right', '오른쪽', '방향'],
  ['⚪', 'circle', '동그라미, 원', '모양'], ['🔺', 'triangle', '세모, 삼각형', '모양'],
  ['🟦', 'square', '네모, 사각형', '모양'], ['❤️', 'heart', '하트, 마음', '모양'],
  // 1.41: more picture words for older children.
  ['🐺', 'wolf', '늑대', '동물'], ['🦌', 'deer', '사슴', '동물'],
  ['🐿️', 'squirrel', '다람쥐', '동물'], ['🦔', 'hedgehog', '고슴도치', '동물'],
  ['🦓', 'zebra', '얼룩말', '동물'], ['🦛', 'hippo', '하마', '동물'],
  ['🦏', 'rhino', '코뿔소', '동물'], ['🐊', 'crocodile', '악어', '동물'],
  ['🦅', 'eagle', '독수리', '동물'], ['🦉', 'owl', '부엉이', '동물'],
  ['🐌', 'snail', '달팽이', '동물'], ['🕷️', 'spider', '거미', '동물'],
  ['🦀', 'crab', '게', '동물'], ['🦜', 'parrot', '앵무새', '동물'],
  ['🐐', 'goat', '염소', '동물'], ['🐫', 'camel', '낙타', '동물'],
  ['🐞', 'ladybug', '무당벌레', '동물'], ['🦩', 'flamingo', '홍학', '동물'],
  ['🥝', 'kiwi', '키위', '과일'], ['🥭', 'mango', '망고', '과일'],
  ['🍈', 'melon', '멜론', '과일'], ['🥥', 'coconut', '코코넛', '과일'],
  ['🥑', 'avocado', '아보카도', '과일'],
  ['🍆', 'eggplant', '가지', '음식'], ['🥦', 'broccoli', '브로콜리', '음식'],
  ['🥒', 'cucumber', '오이', '음식'], ['🌶️', 'pepper', '고추', '음식'],
  ['🧅', 'onion', '양파', '음식'], ['🍄', 'mushroom', '버섯', '음식'],
  ['🥜', 'peanut', '땅콩', '음식'], ['🍯', 'honey', '꿀', '음식'],
  ['🥞', 'pancake', '팬케이크', '음식'], ['🍟', 'French fries', '감자튀김', '음식'],
  ['🌭', 'hot dog', '핫도그', '음식'], ['🥪', 'sandwich', '샌드위치', '음식'],
  ['🍣', 'sushi', '초밥', '음식'], ['🍙', 'rice ball', '주먹밥', '음식'],
  ['🍲', 'soup', '국, 수프', '음식'], ['🥗', 'salad', '샐러드', '음식'],
  ['🍿', 'popcorn', '팝콘', '음식'], ['🍩', 'donut', '도넛', '음식'],
  ['🧁', 'cupcake', '컵케이크', '음식'], ['🍵', 'tea', '차', '음식'],
  ['🧂', 'salt', '소금', '음식'],
  ['💇', 'hair', '머리카락', '몸'], ['👅', 'tongue', '혀', '몸'],
  ['🦴', 'bone', '뼈', '몸'], ['👆', 'finger', '손가락', '몸'],
  ['👩‍🍳', 'cook', '요리사', '사람'], ['👨‍🚒', 'firefighter', '소방관', '사람'],
  ['👩‍🌾', 'farmer', '농부', '사람'], ['👨‍🔬', 'scientist', '과학자', '사람'],
  ['👩‍🎨', 'artist', '화가, 예술가', '사람'], ['👨‍✈️', 'pilot', '조종사', '사람'],
  ['👩‍🚀', 'astronaut', '우주 비행사', '사람'], ['🤴', 'prince', '왕자', '사람'],
  ['👸', 'princess', '공주', '사람'], ['👑', 'king', '왕', '사람'],
  ['🧙', 'wizard', '마법사', '사람'], ['🤡', 'clown', '광대', '사람'],
  ['🏥', 'hospital', '병원', '장소'], ['🏦', 'bank', '은행', '장소'],
  ['🏪', 'store', '가게', '장소'], ['🏰', 'castle', '성', '장소'],
  ['🏞️', 'park', '공원', '장소'], ['🏖️', 'beach', '해변', '장소'],
  ['🏛️', 'museum', '박물관', '장소'], ['⛪', 'church', '교회', '장소'],
  ['🗼', 'tower', '탑', '장소'], ['🌉', 'bridge', '다리', '장소'],
  ['🏙️', 'city', '도시', '장소'], ['🏝️', 'island', '섬', '장소'],
  ['🌋', 'volcano', '화산', '장소'], ['🏜️', 'desert', '사막', '장소'],
  ['🌲', 'forest', '숲', '장소'],
  ['🛵', 'scooter', '스쿠터', '탈것'], ['🚑', 'ambulance', '구급차', '탈것'],
  ['🚜', 'tractor', '트랙터', '탈것'], ['🚤', 'boat', '보트', '탈것'],
  ['🛸', 'UFO', '유에프오, 비행접시', '탈것'], ['🚓', 'police car', '경찰차', '탈것'],
  ['🚇', 'subway', '지하철', '탈것'], ['🛹', 'skateboard', '스케이트보드', '탈것'],
  ['🏀', 'basketball', '농구', '운동과 음악'], ['⚾', 'baseball', '야구', '운동과 음악'],
  ['🎾', 'tennis', '테니스', '운동과 음악'], ['🏸', 'badminton', '배드민턴', '운동과 음악'],
  ['🏓', 'ping-pong', '탁구', '운동과 음악'], ['⛸️', 'skate', '스케이트', '운동과 음악'],
  ['🎮', 'video game', '비디오 게임', '운동과 음악'], ['🎲', 'dice', '주사위', '운동과 음악'],
  ['🎹', 'piano', '피아노', '운동과 음악'], ['🎸', 'guitar', '기타', '운동과 음악'],
  ['🎻', 'violin', '바이올린', '운동과 음악'], ['🎺', 'trumpet', '트럼펫', '운동과 음악'],
  ['🥇', 'medal', '메달', '운동과 음악'], ['🏆', 'trophy', '트로피', '운동과 음악'],
  ['⛄', 'snowman', '눈사람', '자연'], ['⚡', 'lightning', '번개', '자연'],
  ['🌵', 'cactus', '선인장', '자연'], ['🌻', 'sunflower', '해바라기', '자연'],
  ['🌹', 'rose', '장미', '자연'], ['🌱', 'sprout', '새싹', '자연'],
  ['🌍', 'earth', '지구', '자연'], ['🪐', 'planet', '행성', '자연'],
  ['💎', 'diamond', '다이아몬드', '자연'], ['🍂', 'autumn', '가을', '자연'],
  ['💡', 'light', '전등, 빛', '집과 물건'], ['🔦', 'flashlight', '손전등', '집과 물건'],
  ['📷', 'camera', '카메라', '집과 물건'], ['💻', 'computer', '컴퓨터', '집과 물건'],
  ['🛁', 'bathtub', '욕조', '집과 물건'], ['🚿', 'shower', '샤워', '집과 물건'],
  ['🧼', 'soap', '비누', '집과 물건'], ['🧽', 'sponge', '스펀지', '집과 물건'],
  ['🗑️', 'trash can', '쓰레기통', '집과 물건'], ['🧺', 'basket', '바구니', '집과 물건'],
  ['🔔', 'bell', '종', '집과 물건'], ['🕯️', 'candle', '양초', '집과 물건'],
  ['🧲', 'magnet', '자석', '집과 물건'], ['🔨', 'hammer', '망치', '집과 물건'],
  ['✉️', 'letter', '편지', '집과 물건'], ['📦', 'box', '상자', '집과 물건'],
  ['🎀', 'ribbon', '리본', '집과 물건'], ['💰', 'money', '돈', '집과 물건'],
  ['🗺️', 'map', '지도', '집과 물건'], ['⌚', 'watch', '손목시계', '집과 물건'],
  ['🍴', 'fork', '포크', '집과 물건'], ['🥄', 'spoon', '숟가락', '집과 물건'],
  ['🥢', 'chopsticks', '젓가락', '집과 물건'],
  ['🧥', 'coat', '외투, 코트', '옷'], ['🎩', 'hat', '모자', '옷'],
  ['🧣', 'scarf', '목도리', '옷'], ['🩳', 'shorts', '반바지', '옷'],
  ['👢', 'boots', '부츠', '옷'], ['💍', 'ring', '반지', '옷'],
  ['👔', 'necktie', '넥타이', '옷'],
  ['🤔', 'think', '생각하다', '동작'], ['😂', 'laugh', '웃다', '동작'],
  ['😭', 'cry', '울다', '동작'], ['🚴', 'ride', '타다', '동작'],
  ['🧗', 'climb', '오르다', '동작'], ['👋', 'wave', '손을 흔들다', '동작'],
  ['🎣', 'fishing', '낚시', '동작'], ['🛍️', 'buy', '사다', '동작'],
  ['🔍', 'search', '찾다', '동작'],
  ['😍', 'love', '사랑하다', '기분'], ['😎', 'cool', '멋진', '기분'],
  ['🤩', 'excited', '신이 난', '기분'], ['🥱', 'bored', '지루한', '기분'],
  ['🌅', 'morning', '아침', '시간과 날'], ['🌃', 'night', '밤', '시간과 날'],
  ['📅', 'calendar', '달력', '시간과 날'], ['🎂', 'birthday', '생일', '시간과 날'],
  ['🎄', 'Christmas', '크리스마스', '시간과 날'], ['🎃', 'Halloween', '핼러윈', '시간과 날'],
  ['💯', 'hundred', '백, 100', '숫자'],
  ['🖊️', 'pen', '펜', '학교'], ['🔬', 'microscope', '현미경', '학교'],
];

// Groups ordered from easiest to harder so new words arrive in a sensible
// order (priority 10 → first).
const kidsGroupOrder = [
  '동물', '과일', '색깔', '숫자', '가족', '음식', '몸', '탈것', '장난감',
  '자연', '옷', '학교', '집과 물건', '기분', '동작', '사람', '방향', '모양',
  '장소', '운동과 음악', '시간과 날',
];

function slug(value) {
  return value
    .toLowerCase()
    .normalize('NFKD')
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-|-$/g, '');
}

function acceptedAnswers(meaning) {
  return [
    ...new Set([
      meaning,
      ...meaning.split(/[,;/]/u).map((part) => part.trim()).filter(Boolean),
    ]),
  ];
}

function buildKidsPack() {
  const seenTerms = new Set();
  const seenPictures = new Set();
  const items = [];
  for (const [emoji, term, meaning, group] of kidsWords) {
    const key = term.toLowerCase();
    if (seenTerms.has(key)) throw new Error(`duplicate kids term: ${term}`);
    if (seenPictures.has(emoji)) throw new Error(`duplicate picture: ${emoji}`);
    seenTerms.add(key);
    seenPictures.add(emoji);
    const rank = kidsGroupOrder.indexOf(group);
    if (rank < 0) throw new Error(`unknown kids group: ${group}`);
    items.push({
      id: `sprache-en-kids-${slug(term)}`,
      type: 'word',
      language: 'en',
      term,
      meaning,
      accepted_answers: acceptedAnswers(meaning),
      emoji,
      group: '어린이 그림 단어',
      tags: ['어린이', group],
      level: '어린이',
      priority: Math.max(1, 10 - Math.floor((rank * 10) / kidsGroupOrder.length)),
    });
  }
  return {
    schemaVersion: 1,
    id: 'sprache-en-kids-picture-words-2026-12',
    title: '어린이 그림 영단어',
    description: `그림과 소리로 배우는 초등 영단어 ${items.length}개입니다. 동물·과일·색깔·숫자처럼 쉬운 묶음부터 차례로 나옵니다.`,
    language: 'en',
    version: '1.1.0',
    revision: 2,
    publishedAt,
    license: 'CC0-1.0',
    attribution: 'Sprache 프로젝트 작성 (그림은 시스템 이모지)',
    items,
  };
}

async function readNgslHeadwords() {
  const lines = (await readFile(join(sourceDir, 'ngsl-1.2-teaching.csv'), 'utf8'))
    .split(/\r?\n/u)
    .filter((line) => line && !line.startsWith('#'));
  return lines
    .slice(1)
    .map((line) => line.split(',')[0].trim())
    .filter(Boolean);
}

async function readGradedRank() {
  const rank = new Map();
  const lines = (await readFile(join(sourceDir, 'ngsl-gr-rank.csv'), 'utf8'))
    .replace(/^﻿/u, '')
    .split(/\r?\n/u)
    .slice(1);
  for (const line of lines) {
    const [id, word] = line.split(',');
    if (!word) continue;
    const key = word.trim().toLowerCase();
    if (!rank.has(key)) rank.set(key, Number(id));
  }
  return rank;
}

async function buildHighSchoolPack() {
  const glosses = new Map();
  for (const file of [
    'sprache-en-toss-speaking-core-2026-09',
    'sprache-en-toeic-service-core-2026-09',
    'sprache-en-tufs-core-2026-09',
  ]) {
    const pack = JSON.parse(await readFile(join(packDir, `${file}.json`), 'utf8'));
    for (const item of pack.items) {
      if (item.type !== 'word') continue;
      const key = item.term.toLowerCase();
      if (!glosses.has(key)) glosses.set(key, item);
    }
  }
  const rank = await readGradedRank();
  const headwords = [...new Set((await readNgslHeadwords()).map((w) => w.toLowerCase()))];
  const ordered = headwords
    .map((word, index) => ({ word, index, rank: rank.get(word) ?? 100000 + index }))
    .sort((left, right) => left.rank - right.rank || left.index - right.index);
  const items = [];
  const missing = [];
  ordered.forEach(({ word }, position) => {
    const gloss = glosses.get(word);
    if (!gloss) {
      missing.push(word);
      return;
    }
    const bucket = Math.floor((position * 10) / ordered.length);
    const level = ['기초', '기초', '기초', '중급', '중급', '중급', '심화', '심화', '심화', '심화'][bucket];
    items.push({
      id: `sprache-en-hs-ngsl-${slug(word)}`,
      type: 'word',
      language: 'en',
      term: gloss.term,
      meaning: gloss.meaning,
      accepted_answers: gloss.accepted_answers ?? acceptedAnswers(gloss.meaning),
      ...(gloss.part_of_speech ? { part_of_speech: gloss.part_of_speech } : {}),
      group: '고등 필수 영단어',
      tags: ['고등', 'NGSL', level],
      level,
      priority: 10 - bucket,
    });
  });
  if (missing.length > 0) {
    throw new Error(`NGSL headwords without a Korean meaning: ${missing.slice(0, 20).join(', ')}`);
  }
  return {
    schemaVersion: 1,
    id: 'sprache-en-highschool-ngsl-2026-12',
    title: '고등 필수 영단어 (NGSL 핵심)',
    description: `영어 글의 약 90%를 차지하는 핵심어 ${items.length}개를 자주 쓰는 순서로 담았습니다. 수능·내신 독해의 기본 어휘입니다.`,
    language: 'en',
    version: '1.0.0',
    revision: 1,
    publishedAt,
    license: 'CC BY-SA 4.0',
    attribution:
      'New General Service List 1.2 and NGSL-GR by Browne, Culligan and Phillips (CC BY-SA 4.0); Korean meanings from TUFS, Korean Wiktionary, Open English-Korean Dictionary, and Sprache editorial review',
    items,
  };
}

async function buildElementaryPack(kidsPack) {
  // Curated by the Sprache project for Korean elementary grades 3–6.
  const lines = (await readFile(join(sourceDir, 'elementary-core-words.txt'), 'utf8'))
    .split(/\r?\n/u)
    .map((line) => line.trim())
    .filter((line) => line && !line.startsWith('#'));
  const pictureTerms = new Set(kidsPack.items.map((item) => item.term.toLowerCase()));
  const seen = new Set();
  const rows = [];
  for (const line of lines) {
    const [stage, term, meaning] = line.split('|').map((part) => part?.trim());
    if (!['34', '56'].includes(stage) || !term || !meaning) {
      throw new Error(`bad elementary line: ${line}`);
    }
    const key = term.toLowerCase();
    if (seen.has(key) || pictureTerms.has(key)) continue;
    seen.add(key);
    rows.push({ stage, term, meaning });
  }
  const items = rows.map(({ stage, term, meaning }, position) => {
    const level = stage === '34' ? '초등 3-4학년' : '초등 5-6학년';
    return {
      id: `sprache-en-elem-${slug(term)}`,
      type: 'word',
      language: 'en',
      term,
      meaning,
      accepted_answers: acceptedAnswers(meaning),
      group: '초등 필수 영단어',
      tags: ['초등', level],
      level,
      priority: 10 - Math.floor((position * 10) / rows.length),
    };
  });
  return {
    schemaVersion: 1,
    id: 'sprache-en-elementary-core-2026-12',
    title: '초등 필수 영단어',
    description: `초등 3~6학년 교과 수준의 영단어 ${items.length}개입니다. 3·4학년과 5·6학년 두 단계로 나뉘며, 그림 단어 팩과 겹치는 단어는 뺐습니다.`,
    language: 'en',
    version: '1.0.0',
    revision: 1,
    publishedAt,
    license: 'CC0-1.0',
    attribution: 'Sprache 프로젝트 작성 (초등 3~6학년 교과 수준 어휘)',
    items,
  };
}

async function writeOrCheck(path, content) {
  if (check) {
    const current = await readFile(path, 'utf8').catch(() => '');
    if (current !== content) throw new Error(`stale family pack: ${path}`);
    return;
  }
  await writeFile(path, content, 'utf8');
}

const kidsPack = buildKidsPack();
const packs = [
  kidsPack,
  await buildElementaryPack(kidsPack),
  await buildHighSchoolPack(),
];
for (const pack of packs) {
  const content = `${JSON.stringify(pack, null, 2)}\n`;
  await writeOrCheck(join(packDir, `${pack.id}.json`), content);
  await writeOrCheck(join(assetDir, `${pack.id}.json`), content);
  console.log(`${check ? 'checked' : 'wrote'} ${pack.id}: ${pack.items.length} items`);
}
