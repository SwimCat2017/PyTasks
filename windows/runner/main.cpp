#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include "flutter_window.h"
#include "utils.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // ── Single-instance guard ─────────────────────────────────────────────
  // Только ОДИН экземпляр приложения. Второй (запущенный пользователем
  // из Проводника или из ярлыка) не открывает своё окно — он будит уже
  // запущенный через именованное событие, и сразу выходит. Это важно
  // для глобальной горячей клавиши: два экземпляра одновременно её
  // зарегистрировать не смогут (Windows не даст), а второй экземпляр
  // молча ничего бы не делал.
  //
  // Механизм: CreateMutexW с уникальным именем. Если ERROR_ALREADY_EXISTS
  // — экземпляр уже есть. Уникальное имя — по имени программы (без
  // пользовательских данных в пути): разные пользователи Windows
  // получат разные mutex'ы, что нам и нужно.
  HANDLE single_instance_mutex =
      ::CreateMutexW(nullptr, TRUE, L"py_tasks2_single_instance_mutex");
  if (single_instance_mutex == nullptr) {
    // Не смогли создать mutex — не блокируем запуск (лучше открыть
    // второй экземпляр, чем не открыть ни одного).
  } else if (::GetLastError() == ERROR_ALREADY_EXISTS) {
    // Уже есть запущенный экземпляр — будим его и выходим.
    // FindWindow + ShowWindow: находим окно по заголовку и разворачиваем
    // (если свёрнуто — восстанавливаем, если скрыто — показываем).
    // Заголовок совпадает с тем, что передаётся в window.Create(...).
    HWND existing = ::FindWindowW(nullptr, L"py_tasks2");
    if (existing != nullptr) {
      if (::IsIconic(existing)) {
        ::ShowWindow(existing, SW_RESTORE); // свёрнутое — развернуть
      } else {
        ::ShowWindow(existing, SW_SHOW);    // скрытое — показать
      }
      ::SetForegroundWindow(existing);       // поднять поверх других окон
    }
    if (single_instance_mutex != nullptr) {
      ::CloseHandle(single_instance_mutex);
    }
    return EXIT_SUCCESS;
  }

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 720);
  if (!window.Create(L"py_tasks2", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
