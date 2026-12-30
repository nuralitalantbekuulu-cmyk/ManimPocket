enum LessonExerciseType {
  fillInTheBlank('Заполни пропуск'),
  codeBlocks('Собери из блоков'),
  liveChallenge('Live Challenge');

  const LessonExerciseType(this.label);

  final String label;
}

class MicroLesson {
  const MicroLesson({
    required this.id,
    required this.levelNumber,
    required this.levelTitle,
    required this.title,
    required this.durationMin,
    required this.xpReward,
    required this.exerciseType,
    required this.summary,
    required this.audioScript,
    required this.audioDurationSec,
    required this.formulaDisplay,
    required this.codeTemplate,
    this.blankOptions = const [],
    this.correctBlankAnswer,
    this.codeBlockOptions = const [],
    this.correctBlockOrder = const [],
    this.sandboxFileName,
    this.sandboxCode,
  });

  final String id;
  final int levelNumber;
  final String levelTitle;
  final String title;
  final int durationMin;
  final int xpReward;
  final LessonExerciseType exerciseType;
  final String summary;
  final String audioScript;
  final double audioDurationSec;
  final String formulaDisplay;
  final String codeTemplate;

  // Fill-in-the-blank
  final List<String> blankOptions;
  final String? correctBlankAnswer;

  // Code blocks ordering
  final List<String> codeBlockOptions;
  final List<String> correctBlockOrder;

  // Live Challenge handoff to Pocket Playground
  final String? sandboxFileName;
  final String? sandboxCode;
}

const List<MicroLesson> kInitialMicroLessons = [
  MicroLesson(
    id: 'lesson_1_scene',
    levelNumber: 1,
    levelTitle: 'Уровень 1 • Основы',
    title: 'Первая сцена и фигуры',
    durationMin: 3,
    xpReward: 25,
    exerciseType: LessonExerciseType.fillInTheBlank,
    summary:
        'Каждая анимация Manim — это класс-наследник Scene с методом construct(self). Внутри него создаются объекты (Circle, Square, Dot, Arrow) и запускаются через self.play().',
    audioScript:
        'В Manim всё начинается со сцены. Наследуем класс от Scene, объявляем construct и рисуем голубую окружность командой self.play(Create(circle)).',
    audioDurationSec: 18.0,
    formulaDisplay: 'class MyScene(Scene) → construct(self)',
    codeTemplate: '''
from manim import *

class FirstCircle(Scene):
    def construct(self):
        circle = Circle(radius=1.5, color=BLUE)
        self.play(_____(circle))
''',
    blankOptions: ['Create', 'Circle', 'MathTex', 'Scene'],
    correctBlankAnswer: 'Create',
  ),
  MicroLesson(
    id: 'lesson_2_motion',
    levelNumber: 2,
    levelTitle: 'Уровень 2 • Движение и анимации',
    title: 'Плавные трансформации',
    durationMin: 4,
    xpReward: 35,
    exerciseType: LessonExerciseType.codeBlocks,
    summary:
        'Чтобы превратить одну фигуру в другую, используйте Transform(a, b), а для изменения цвета или позиции — свойство .animate. Соберите сцену в правильном порядке.',
    audioScript:
        'Сначала создаём круг и квадрат. Затем показываем круг на экране, превращаем его в квадрат с помощью Transform и плавно завершаем паузой.',
    audioDurationSec: 21.0,
    formulaDisplay: 'Circle(BLUE) ⟶ Transform ⟶ Square(GOLD)',
    codeTemplate: 'Соберите строки тела construct(self) в верном порядке:',
    codeBlockOptions: [
      'self.wait(0.5)',
      'circle = Circle(color=BLUE)',
      'self.play(Transform(circle, square))',
      'square = Square(color=YELLOW)',
    ],
    correctBlockOrder: [
      'circle = Circle(color=BLUE)',
      'square = Square(color=YELLOW)',
      'self.play(Transform(circle, square))',
      'self.wait(0.5)',
    ],
  ),
  MicroLesson(
    id: 'lesson_3_latex_voice',
    levelNumber: 3,
    levelTitle: 'Уровень 3 • Формулы LaTeX + Голос',
    title: 'MathTex и VoiceoverScene',
    durationMin: 5,
    xpReward: 50,
    exerciseType: LessonExerciseType.liveChallenge,
    summary:
        'MathTex отображает формулы LaTeX, а VoiceoverScene синхронизирует длительность анимации с вашей речью через run_time=tracker.duration. Откройте сцену в Песочнице и измените формулу или голос!',
    audioScript:
        'Используем MathTex для записи теоремы Пифагора и оборачиваем анимацию в блок with self.voiceover. Длительность tracker.duration сама подстроит скорость письма под голос.',
    audioDurationSec: 24.0,
    formulaDisplay: 'a² + b² = c²   •   run_time = tracker.duration',
    codeTemplate: '''
with self.voiceover(text="Теорема Пифагора!") as tracker:
    self.play(Write(formula), run_time=tracker.duration)
''',
    sandboxFileName: 'Lesson3_VoiceMath.py',
    sandboxCode: '''
from manim import *
from manim_voiceover import VoiceoverScene


class Lesson3VoiceMath(VoiceoverScene):
    def construct(self):
        formula = MathTex(r"a^2 + b^2 = c^2", color=YELLOW, font_size=60)
        box = Circle(radius=2.0, color=BLUE, stroke_width=4.0)

        with self.voiceover(text="Запишем главную формулу прямоугольного треугольника.") as tracker:
            self.play(Write(formula), run_time=tracker.duration)

        with self.voiceover(text="А теперь выделим её окружностью.") as tracker:
            self.play(Create(box), run_time=tracker.duration)
        self.wait(0.6)
''',
  ),
  MicroLesson(
    id: 'lesson_4_axes_3d',
    levelNumber: 4,
    levelTitle: 'Уровень 4 • Графики и 3D',
    title: 'Axes и графики функций',
    durationMin: 5,
    xpReward: 45,
    exerciseType: LessonExerciseType.fillInTheBlank,
    summary:
        'Для графиков используйте Axes() и метод axes.plot(lambda x: ...). Для объёмных поверхностей наследуйте сцену от ThreeDScene и вращайте камеру через move_camera().',
    audioScript:
        'Создаём координатные оси Axes с диапазоном по x и y, а затем строим гладкую параболу x в квадрате методом axes.plot.',
    audioDurationSec: 22.0,
    formulaDisplay: 'f(x) = x²   •   axes.plot(lambda x: x**2)',
    codeTemplate: '''
class GraphDemo(Scene):
    def construct(self):
        axes = _____(x_range=[-3, 3], y_range=[0, 9])
        curve = axes.plot(lambda x: x**2, color=YELLOW)
        self.play(Create(axes), Create(curve))
''',
    blankOptions: ['Axes', 'Circle', 'MathTex', 'Dot'],
    correctBlankAnswer: 'Axes',
  ),
  MicroLesson(
    id: 'lesson_5_dynamics_voice',
    levelNumber: 5,
    levelTitle: 'Уровень 5 • Динамика и Озвучка',
    title: 'ValueTracker и always_redraw',
    durationMin: 6,
    xpReward: 60,
    exerciseType: LessonExerciseType.liveChallenge,
    summary:
        'ValueTracker хранит числовое состояние во времени, а always_redraw автоматически перерисовывает объект при изменении трекера. В связке с VoiceoverScene это позволяет анимировать живые графики под голос диктора!',
    audioScript:
        'Создадим ValueTracker со значением один и привяжем радиус окружности через always_redraw. Пока звучит фраза диктора, круг плавно растёт до радиуса два с половиной.',
    audioDurationSec: 26.0,
    formulaDisplay: 'r = ValueTracker(1.0)  ⟶  always_redraw(Circle)',
    codeTemplate: '''
r = ValueTracker(1.0)
circle = always_redraw(lambda: Circle(radius=r.get_value(), color=BLUE))
with self.voiceover(text="Плавно увеличиваем радиус!") as tracker:
    self.play(r.animate.set_value(2.5), run_time=tracker.duration)
''',
    sandboxFileName: 'Lesson5_ValueTracker.py',
    sandboxCode: '''
from manim import *
from manim_voiceover import VoiceoverScene


class Lesson5ValueTracker(VoiceoverScene):
    def construct(self):
        r = ValueTracker(1.0)
        circle = always_redraw(
            lambda: Circle(radius=r.get_value(), color=BLUE, stroke_width=4.0)
        )
        self.add(circle)

        with self.voiceover(text="Смотрите, как плавно растёт радиус окружности!") as tracker:
            self.play(r.animate.set_value(2.4), run_time=tracker.duration)

        with self.voiceover(text="А теперь вернём его обратно.") as tracker:
            self.play(r.animate.set_value(1.0), run_time=tracker.duration)
''',
  ),
];
