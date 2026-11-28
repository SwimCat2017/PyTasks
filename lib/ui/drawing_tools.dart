// ─────────────────────────────────────────────────────────────────────────
// drawing_tools.dart — какие инструменты рисования показывать (конфиг)
//
// ИНСТРУМЕНТЫ КОНФИГОМ: блок «Рисунок» показывает ровно те инструменты,
// что перечислены ниже. Добавить инструмент — дописать строку; убрать —
// удалить строку. Порядок списка = порядок на панели.
//
// Полный набор enum ToolType пакета markdraw: hand, select, rectangle,
// diamond, ellipse, arrow, line, freedraw, text, frame, eraser, laser.
//
// НЕ ВОШЛИ в дефолт (согласовано): hand — панорама (масштаб и так
// жестом), frame — рамки-группы больших схем, laser — «указка»
// презентаций.
// ─────────────────────────────────────────────────────────────────────────

import 'package:markdraw/markdraw.dart' hide TextAlign;

/// Инструменты блока «Рисунок» по умолчанию.
const List<ToolType> drawingDefaultTools = [
  ToolType.select, // 1 — выделение, перенос, изменение размера
  ToolType.rectangle, // 2 — прямоугольник
  ToolType.diamond, // 3 — ромб
  ToolType.ellipse, // 4 — овал
  ToolType.arrow, // 5 — стрелка
  ToolType.line, // 6 — линия
  ToolType.freedraw, // 7 — карандаш
  ToolType.text, // 8 — подпись
  ToolType.eraser, // 0 — ластик
  // ToolType.laser, // K — лазерная указка
];