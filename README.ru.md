# TMarkdownView

[English](README.md) | [Русский](README.ru.md)

Лёгкий и быстрый нативный VCL-компонент для Delphi (с поддержкой версий от **Delphi 7** до **Delphi 13**), предназначенный для рендеринга документов в формате Markdown без использования тяжёлых сторонних браузерных движков (таких как WebView2 или CEF).

Построен на базе модернизированного нативного ядра [TRichView](https://github.com/bitmakerneo/TRichView) (релиз **v1.0.0**) и включает в себя директивы [sgmVersions](https://github.com/bitmakerneo/sgmVersions).

![Демонстрация TMarkdownView](docs/preview.jpg)

## Возможности

* **Заголовки и якоря (Checkpoints / Slugs):** поддержка уровней заголовков `#`-`######` с автоматической генерацией якорей для навигации внутри документа.
* **Форматирование текста:** жирный шрифт, курсив, жирный курсив, зачёркнутый текст, встроенный код (inline code) и корректная обработка экранированных символов (`\`).
* **Ссылки и обработчики:** поддержка именованных ссылок (`[текст](url)`), автоссылок (URL), внутренних якорных ссылок (`#раздел`) и события `OnLinkClick` для перехвата переходов.
* **Списки:** упорядоченные (`1.`) и неупорядоченные (`-`, `*`, `+`) списки с поддержкой многоуровневой вложенности.
* **Таблицы GFM:** поддержка таблиц GitHub Flavored Markdown (`| col1 | col2 |`) с выравниванием столбцов (`:---`, `:---:`, `---:`), форматированием текста внутри ячеек, выделением и копированием в буфер обмена, а также экспортом в HTML.
* **Блочные элементы и изображения:** цитаты (`>`), горизонтальные разделители (`---`, `***`), многострочные блоки кода с сохранением исходного форматирования и отступов, а также рендеринг локальных изображений (`![alt](path)`, включая поддержку JPEG в Delphi 7).
* **Абзацы, потоки и экспорт в HTML:** умное склеивание строк внутри абзацев, прямая загрузка из файлов или `UTF-8` потоков (`LoadFromStream`), а также встроенный экспорт в HTML (`SaveHTML`).
* **Широкая совместимость и поддержка x86/x64:** работает как в классической Delphi 7 (Win32), так и в современных Unicode-версиях Delphi (Win32 и Win64).

## Связанные проекты

* **[TRichView Modernized Core](https://github.com/bitmakerneo/TRichView)** - одномодульный нативный VCL-движок рендеринга текста, таблиц и печати, лежащий в основе `TMarkdownView`.
* **[MarkdownView TC Plugin](https://github.com/MarkdownViewTCPlugin)** - быстрый нативный LS-плагин (`wlx` / `wlx64`) для **Total Commander** (`F3` / `Ctrl+Q`) на базе `TMarkdownView`.
* **[sgmVersions](https://github.com/bitmakerneo/sgmVersions)** - подключаемый файл директив условной компиляции для определения версий Delphi (`Delphi 2` - `Delphi 13`).

## Структура проекта

* `src/` - основной исходный код компонента `TMarkdownView`.
* `pkg/` - пакеты компонента для разных версий IDE (`MarkdownView_D7`, `MarkdownView_D13` и др.).
* `demo/` (`MarkdownViewDemo.dpr` / `.dproj`) - демонстрационное приложение с рендерингом Markdown в реальном времени, навигацией по ссылкам и экспортом в HTML.
* `test/` (`MarkdownViewTests.dpr`) - набор модульных тестов на базе DUnit (`test\dunit`), покрывающий парсер и логику рендеринга.
* `bin/` и `dcu/` - выходные каталоги для скомпилированных бинарников (`bin\`, `bin\x64\`) и промежуточных модулей (`d7`, `d13\x86`, `d13\x64`).

## Быстрый старт

### Установка в IDE
1. Убедитесь, что путь к [TRichView](https://github.com/bitmakerneo/TRichView) (релиз **v1.0.0**) добавлен в **Search Path** вашей IDE (файл `sgmVersions.inc` уже включён в каталог `src/`).
2. Откройте группу проектов `pgMain.groupproj` или выберите пакет под вашу версию IDE в папке `pkg/` (например, `MarkdownView_D7.dpk` для Delphi 7 или `MarkdownView_D13.dproj` для Delphi 13).
3. В менеджере проектов нажмите правой кнопкой мыши по пакету и выполните **Compile**, а затем **Install**.
4. Перетащите `TMarkdownView` на VCL-форму из палитры компонентов (убедитесь, что путь к `src/` добавлен в **Library Path** вашей IDE, если планируете использовать компонент в других проектах).

### Пример использования в коде

```delphi
uses
  MarkdownView;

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
procedure TForm1.MarkdownView1LinkClick(Sender: TObject; const URL: string);
begin
  // Перехват внутренних якорных ссылок (#раздел) или открытие внешних ссылок в браузере
  ShellExecute(Handle, 'open', PChar(URL), nil, nil, SW_SHOWNORMAL);
end;
```

## Тестирование

Проект включает набор модульных тестов на базе **DUnit**, расположенный в каталоге `test/` (`MarkdownViewTests.dpr`). Для запуска тестов откройте `pgMain.groupproj`, активируйте `MarkdownViewTests`, выполните сборку и запустите скомпилированный исполняемый файл из `bin\` (Win32) или `bin\x64\` (Win64).

## Лицензия

Распространяется под лицензией MIT. Подробности смотрите в файле `LICENSE`.