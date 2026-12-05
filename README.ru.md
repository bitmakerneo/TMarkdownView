# TMarkdownView (VCL & FireMonkey)

[English](README.md) | [Русский](README.ru.md)

Лёгкий и быстрый нативный компонент для рендеринга документов Markdown в Delphi (**Delphi 7** – **Delphi 13**, **VCL** и **FireMonkey**), не требующий тяжёлых сторонних браузерных движков (таких как WebView2 или CEF).

Построен на базе модернизированного кроссплатформенного ядра [TRichView](https://github.com/bitmakerneo/TRichView) (**v1.1.0+**) и включает в себя директивы [sgmVersions](https://github.com/bitmakerneo/sgmVersions).

![Демонстрация TMarkdownView](docs/preview.jpg)

## Возможности

* **Поддержка VCL и FireMonkey (кроссплатформенность):**
  * `TMarkdownView` (`src/MarkdownView.pas`) — нативный VCL-компонент для **Delphi 7 – Delphi 13** (Win32 / Win64).
  * `TMarkdownViewFMX` (`src/MarkdownViewFMX.pas`) — нативный кроссплатформенный FireMonkey-компонент для **Windows, macOS, Linux, Android и iOS**.
  * `MarkdownParserEngine` (`src/MarkdownParserEngine.pas`) — общее платформенно-независимое ядро парсера Markdown.
* **Заголовки и якоря (Checkpoints / Slugs):** поддержка уровней заголовков `#`-`######` с автоматической генерацией якорей для навигации внутри документа.
* **Форматирование текста:** жирный шрифт, курсив, жирный курсив, зачёркнутый текст, встроенный код (inline code) и корректная обработка экранированных символов (`\`).
* **Ссылки и обработчики:** поддержка именованных ссылок (`[текст](url)`), автоссылок (URL), внутренних якорных ссылок (`#раздел`) и события `OnLinkClick` для перехвата переходов.
* **Списки:** упорядоченные (`1.`) и неупорядоченные (`-`, `*`, `+`) списки с поддержкой многоуровневой вложенности.
* **Таблицы GFM:** поддержка таблиц GitHub Flavored Markdown (`| col1 | col2 |`) с выравниванием столбцов (`:---`, `:---:`, `---:`), форматированием текста внутри ячеек, выделением и копированием в буфер обмена, а также экспортом в HTML.
* **Блочные элементы и изображения:** цитаты (`>`), горизонтальные разделители (`---`, `***`), многострочные блоки кода с сохранением исходного форматирования и отступов, а также рендеринг локальных изображений (`![alt](path)`, включая JPEG в Delphi 7 и кроссплатформенный `TBitmap` в FMX).
* **Абзацы, потоки, экспорт в HTML и предпросмотр печати:** умное склеивание строк внутри абзацев, прямая загрузка из файлов или `UTF-8` потоков (`LoadFromStream`), встроенный экспорт в HTML (`SaveHTML`) и предпросмотр страниц A4 (`TRVPrint` / `TRVPrintFMX`).

## Связанные проекты

* **[TRichView Modernized Core](https://github.com/bitmakerneo/TRichView)** - кроссплатформенный нативный VCL- и FireMonkey-движок рендеринга текста, таблиц и печати (**v1.1.0+**), лежащий в основе `TMarkdownView`.
* **[MarkdownView TC Plugin](https://github.com/bitmakerneo/MarkdownViewTCPlugin)** - быстрый нативный LS-плагин (`wlx` / `wlx64`) для **Total Commander** (`F3` / `Ctrl+Q`) на базе `TMarkdownView`.
* **[sgmVersions](https://github.com/bitmakerneo/sgmVersions)** - подключаемый файл директив условной компиляции для определения версий Delphi (`Delphi 2` - `Delphi 13`).

## Структура проекта

* `src/` - общее ядро парсера (`MarkdownParserEngine.pas`), VCL- (`MarkdownView.pas`) и FireMonkey- (`MarkdownViewFMX.pas`) компоненты.
* `pkg/` и `pkg.fmx/` - пакеты для установки компонентов в IDE (`MarkdownView_D7`, `MarkdownView_D13` и `MarkdownViewFMX_D13`).
* `demo/` и `demo.fmx/` - демонстрационные приложения для VCL и FireMonkey с рендерингом Markdown в реальном времени, навигацией по ссылкам, экспортом в HTML и предпросмотром страниц A4.
* `test/` и `test.fmx/` - наборы модульных тестов: **DUnit** для VCL (`MarkdownViewTests.dpr` - 11 тестов) и **DUnitX** для FMX (`MarkdownViewFMXTests.dpr` - 8 тестов).
* `bin/`, `dcu/` и `dcu.fmx/` - выходные каталоги для скомпилированных бинарников и промежуточных модулей.

## Быстрый старт

### Установка в IDE
1. Убедитесь, что [TRichView](https://github.com/bitmakerneo/TRichView) (**v1.1.0+**) установлен или добавлен в **Search Path** вашей IDE (файл `sgmVersions.inc` уже включён в каталог `src/`).
2. Откройте пакет, соответствующий вашей библиотеке и версии IDE:
   * **VCL (Delphi 7):** `pkg/MarkdownView_D7.dpk`
   * **VCL (Delphi 13):** `pkg/MarkdownView_D13.dproj`
   * **FireMonkey (Delphi 13):** `pkg.fmx/MarkdownViewFMX_D13.dproj`
3. В менеджере проектов нажмите правой кнопкой мыши по пакету и выполните **Compile**, а затем **Install**.
4. Перетащите `TMarkdownView` (VCL) или `TMarkdownViewFMX` (FireMonkey) на форму из палитры компонентов (убедитесь, что путь к `src/` добавлен в **Library Path** вашей IDE).

### Пример использования в коде

```delphi
uses
  MarkdownView; // или MarkdownViewFMX для FireMonkey

procedure TForm1.LoadDocument;
var
  LStream: TFileStream;
begin
  // Загрузка напрямую из файла
  MarkdownView1.LoadFromFile('README.md');

  // Или загрузка из UTF-8 потока
  LStream := TFileStream.Create('README.md', fmOpenRead or fmShareDenyWrite);
  try
    MarkdownView1.LoadFromStream(LStream);
  finally
    LStream.Free;
  end;

  // Или присвоение текста Markdown / TStrings напрямую
  // MarkdownView1.MarkdownText := '# Hello, World!' + sLineBreak + 'Text with **bold** styling.';
  // MarkdownView1.MarkdownLines := Memo1.Lines;
end;
```

### Обработка кликов по ссылкам

```delphi
procedure TForm1.MarkdownView1LinkClick(const aSender: TObject; const aUrl: string);
begin
  // Перехват внутренних якорных ссылок (#раздел) или открытие внешних ссылок в браузере
end;
```

## Тестирование

* **VCL (DUnit):** Откройте `test/MarkdownViewTests.dpr` (или `pgMain.groupproj`), выполните сборку и запустите `MarkdownViewTests.exe` (**11 тестов**).
* **FireMonkey (DUnitX):** Откройте `test.fmx/MarkdownViewFMXTests.dpr` (или `pgMainFMX.groupproj`), выполните сборку и запустите `MarkdownViewFMXTests.exe` (**8 тестов**).

## Лицензия

Распространяется под лицензией MIT. Подробности смотрите в файле `LICENSE`.