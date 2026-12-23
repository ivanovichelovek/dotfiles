#include <algorithm>
#include <array>
#include <charconv>
#include <cstdio>
#include <cstdlib>
#include <filesystem>
#include <iostream>
#include <print>
#include <regex>
#include <sstream>
#include <stdexcept>
#include <string>
#include <string_view>
#include <vector>

std::string ShellQuote(std::string_view value) {
  std::string quoted = "'";
  for (char ch : value) {
    quoted += ch == '\'' ? "'\\''" : std::string(1, ch);
  }
  return quoted + "'";
}

template <typename Integer>
bool ParseInteger(std::string_view value, Integer &number) {
  if (value.empty()) {
    return false;
  }
  auto [end, error] = std::from_chars(value.data(), value.data() + value.size(), number);
  return error == std::errc{} && end == value.data() + value.size();
}

constexpr auto usage =
    "Использование:\n"
    "  yt-download video [--name=ЗАПРОС] [-n ЧИСЛО] [--mp3] [--preview]\n"
    "  yt-download author --author=КАНАЛ [-n ЧИСЛО] [--sort=latest|oldest|popular] [--mp3] [--preview]\n"
    "  yt-download playlist --author=КАНАЛ [--playlist=НАЗВАНИЕ_ИЛИ_ID_ИЛИ_URL] [-n ЧИСЛО] [--mp3] [--preview]\n"
    "  -n, --number задают число результатов. --no-preview отключает превью.\n";

struct Options {
  std::string_view mode;
  std::string_view name;
  std::string_view author;
  std::string_view playlist;
  std::string_view sort = "latest";
  int count = 0;
  bool mp3 = false;
  bool preview = false;
};

Options ParseOptions(int argc, char **argv) {
  Options options;
  if (argc < 2) {
    throw std::runtime_error("Укажите режим.");
  }
  options.mode = argv[1];
  if (options.mode != "video" && options.mode != "author" && options.mode != "playlist") {
    throw std::runtime_error("Неизвестный режим.");
  }
  for (int i = 2; i < argc; ++i) {
    const std::string_view argument = argv[i];
    const auto equals = argument.find('=');
    const auto key = argument.substr(0, equals);
    auto value = [&]() -> std::string_view {
      if (equals != std::string_view::npos) {
        return argument.substr(equals + 1);
      }
      if (i + 1 < argc && !std::string_view(argv[i + 1]).starts_with('-')) {
        return argv[++i];
      }
      throw std::runtime_error("Укажите значение для " + std::string(key) + ".");
    };

    if (key == "-n" || key == "--number") {
      if (!ParseInteger(value(), options.count) || options.count < 1) {
        throw std::runtime_error("Число результатов должно быть положительным целым числом.");
      }
    } else if (key == "--name" && options.mode == "video") {
      options.name = value();
    } else if (key == "--author" && options.mode != "video") {
      options.author = value();
    } else if (key == "--playlist" && options.mode == "playlist") {
      options.playlist = value();
      if (options.playlist.empty()) {
        throw std::runtime_error("Укажите название или ID плейлиста.");
      }
    } else if (key == "--sort" && options.mode == "author") {
      options.sort = value();
      if (options.sort != "latest" && options.sort != "oldest" && options.sort != "popular") {
        throw std::runtime_error("Допустимые значения --sort: latest, oldest, popular.");
      }
    } else if (argument == "--mp3") {
      options.mp3 = true;
    } else if (argument == "--preview" || argument == "--no-preview") {
      options.preview = argument == "--preview";
    } else {
      throw std::runtime_error("Неизвестный параметр для этого режима: " + std::string(argument));
    }
  }
  return options;
}

std::string ChannelUrl(std::string_view author) {
  static const std::regex pattern(
      R"(^(?:(?:https?://)?(?:(?:www|m)\.)?youtube\.com/)?(@[^/?#\s]+|channel/UC[A-Za-z0-9_-]{22}|(?:c|user)/[^/?#\s]+)(?:/(?:videos|playlists|featured|shorts|streams))?/?(?:[?#].*)?$)");
  static const std::regex channel_id(R"(^UC[A-Za-z0-9_-]{22}$)");
  std::cmatch match;
  if (!author.empty() && std::regex_match(author.begin(), author.end(), match, pattern)) {
    return "https://www.youtube.com/" + match[1].str();
  }
  if (!author.empty() && std::regex_match(author.begin(), author.end(), channel_id)) {
    return "https://www.youtube.com/channel/" + std::string(author);
  }
  throw std::runtime_error("В --author укажите @псевдоним, ID или ссылку на канал YouTube.");
}

struct Entry {
  std::string title;
  std::string url;
  std::string id;
  std::string thumbnail;
  long long views = -1;
};

std::vector<Entry> FetchEntries(std::string_view source, int limit, bool playlists = false) {
  std::string command =
      "yt-dlp --flat-playlist --lazy-playlist --simulate --no-colors "
      "--replace-in-metadata title '[\r\n]+' ' ' "
      "--print title --print id --print thumbnail --print view_count";
  if (limit > 0) {
    command += " --playlist-items 1:" + std::to_string(limit);
  }
  command += " -- " + ShellQuote(source);

  FILE *pipe = popen(command.c_str(), "r");
  if (!pipe) {
    throw std::runtime_error("Не удалось запустить yt-dlp.");
  }
  std::string output;
  std::array<char, 4096> buffer;
  while (const auto size = std::fread(buffer.data(), 1, buffer.size(), pipe)) {
    output.append(buffer.data(), size);
  }
  const bool read_error = std::ferror(pipe);
  const int status = pclose(pipe);
  if (read_error || status != 0) {
    throw std::runtime_error("Не удалось получить список через yt-dlp.");
  }

  std::istringstream results(output);
  std::vector<Entry> entries;
  Entry entry;
  std::string views;
  while (std::getline(results, entry.title) && std::getline(results, entry.id) &&
         std::getline(results, entry.thumbnail) &&
         std::getline(results, views)) {
    if (entry.id.empty() || entry.id == "NA") {
      continue;
    }
    entry.views = -1;
    ParseInteger(views, entry.views);
    entry.url = (playlists ? "https://www.youtube.com/playlist?list="
                           : "https://www.youtube.com/watch?v=") + entry.id;
    if (!entry.thumbnail.starts_with("https://") && !entry.thumbnail.starts_with("http://")) {
      entry.thumbnail = playlists ? "" : "https://i.ytimg.com/vi/" + entry.id + "/hqdefault.jpg";
    }
    entries.push_back(entry);
  }
  return entries;
}

struct PreviewDirectory {
  std::filesystem::path path;

  explicit PreviewDirectory(bool enabled) {
    if (!enabled) {
      return;
    }
    if (std::system("command -v chafa >/dev/null && command -v curl >/dev/null") != 0) {
      std::println(stderr, "Для превью нужны curl и chafa.");
      return;
    }
    char pattern[] = "/tmp/yt-download.XXXXXX";
    if (const char *directory = mkdtemp(pattern)) {
      path = directory;
    } else {
      std::perror("mkdtemp");
    }
  }

  ~PreviewDirectory() {
    if (!path.empty()) {
      std::error_code error;
      std::filesystem::remove_all(path, error);
    }
  }

  void Show(const Entry &entry) const {
    if (path.empty()) {
      return;
    }
    const auto file = ShellQuote((path / "thumbnail").string());
    if (entry.thumbnail.empty() ||
        std::system(("curl -q -fsSL --max-time 15 --proto '=http,https' "
                     "--proto-redir '=http,https' --output " + file +
                     " -- " + ShellQuote(entry.thumbnail) +
                     " && chafa --size 60x20 -- " + file).c_str()) != 0) {
      std::println(stderr, "Не удалось показать миниатюру для «{}».", entry.title);
    }
  }
};

void PrintEntries(const std::vector<Entry> &entries, bool preview, bool show_urls) {
  if (entries.empty()) {
    throw std::runtime_error("Ничего не найдено.");
  }
  const PreviewDirectory previews(preview);
  for (std::size_t i = 0; i < entries.size(); ++i) {
    const auto &entry = entries[i];
    std::println("{}. {}", i + 1, entry.title);
    if (show_urls) {
      std::println("   {}", entry.url);
    }
    std::fflush(stdout);
    previews.Show(entry);
  }
}

int Download(std::string_view url, bool mp3, bool whole_playlist = false) {
  const char *home = std::getenv("HOME");
  if (!home || !*home) {
    throw std::runtime_error("Переменная HOME не задана.");
  }
  const auto downloads = std::filesystem::path(home) / "Downloads";
  std::filesystem::create_directories(downloads);

  std::string command = whole_playlist ? "yt-dlp --yes-playlist" : "yt-dlp --no-playlist";
  command += " -P " + ShellQuote(downloads.string());
  if (mp3) {
    command += " -f bestaudio --extract-audio --audio-format mp3";
  }
  command += " -- " + ShellQuote(url);
  return std::system(command.c_str()) == 0 ? 0 : 1;
}

std::string ReadAnswer() {
  std::fflush(stdout);
  std::string answer;
  std::getline(std::cin, answer);
  return answer;
}

std::size_t ParseSelection(std::string_view answer, std::size_t size) {
  if (answer.empty()) {
    return 0;
  }
  std::size_t selected = 0;
  if (!ParseInteger(answer, selected) || selected > size) {
    throw std::runtime_error("Неверный номер.");
  }
  return selected;
}

int OfferVideoDownload(const std::vector<Entry> &videos, bool mp3,
                       std::string_view playlist_url = {}) {
  std::print("Выберите видео для скачивания (1–{}, ", videos.size());
  if (!playlist_url.empty()) {
    std::print("a — скачать весь плейлист, ");
  }
  std::print("0 — отмена): ");
  const auto answer = ReadAnswer();
  if (!playlist_url.empty() && (answer == "a" || answer == "A")) {
    return Download(playlist_url, mp3, true);
  }
  const auto selected = ParseSelection(answer, videos.size());
  return selected == 0 ? 0 : Download(videos[selected - 1].url, mp3);
}

int DownloadVideo(const Options &options) {
  const int count = options.count == 0 ? 1 : options.count;
  const auto source = options.name.empty() ? ":ytrec"
                                            : std::format("ytsearch{}:{}", count, options.name);
  const auto videos = FetchEntries(source, count);
  PrintEntries(videos, options.preview, false);
  if (options.count != 0) {
    return OfferVideoDownload(videos, options.mp3);
  }
  std::print("Скачать {}? [y/N] ", options.mp3 ? "аудио" : "это видео");
  const auto answer = ReadAnswer();
  if (answer == "y" || answer == "Y" || answer == "yes" ||
      answer == "д" || answer == "Д" || answer == "да") {
    return Download(videos.front().url, options.mp3);
  }
  return 0;
}

int ListAuthorVideos(const Options &options, const std::string &channel) {
  const int count = options.count == 0 ? 1 : options.count;
  auto videos = FetchEntries(channel + "/videos", options.sort == "latest" ? count : 0);
  if (options.sort == "oldest") {
    std::reverse(videos.begin(), videos.end());
  } else if (options.sort == "popular") {
    std::stable_sort(videos.begin(), videos.end(), [](const Entry &left, const Entry &right) {
      return left.views > right.views;
    });
  }
  if (videos.size() > static_cast<std::size_t>(count)) {
    videos.resize(count);
  }
  PrintEntries(videos, options.preview, true);
  return OfferVideoDownload(videos, options.mp3);
}

int BrowsePlaylist(const Entry &playlist, const Options &options) {
  const auto videos = FetchEntries(playlist.url, options.count == 0 ? 1 : options.count);
  PrintEntries(videos, options.preview, true);
  return OfferVideoDownload(videos, options.mp3, playlist.url);
}

int ListPlaylists(const Options &options, const std::string &channel) {
  const auto playlists = FetchEntries(channel + "/playlists",
                                      options.playlist.empty() ? options.count : 0, true);
  if (options.playlist.empty()) {
    PrintEntries(playlists, options.preview, true);
    std::print("Выберите плейлист (1–{}, 0 — отмена): ", playlists.size());
    const auto selected = ParseSelection(ReadAnswer(), playlists.size());
    return selected == 0 ? 0 : BrowsePlaylist(playlists[selected - 1], options);
  }
  const Entry *match = nullptr;
  bool ambiguous = false;
  for (const auto &playlist : playlists) {
    if (playlist.id == options.playlist || playlist.url == options.playlist) {
      match = &playlist;
      ambiguous = false;
      break;
    }
    if (playlist.title == options.playlist) {
      ambiguous = match != nullptr;
      match = &playlist;
    }
  }
  if (ambiguous) {
    throw std::runtime_error("Несколько плейлистов с таким названием. Укажите ID.");
  }
  if (!match) {
    throw std::runtime_error("Плейлист не найден среди плейлистов канала.");
  }
  return BrowsePlaylist(*match, options);
}

int main(int argc, char **argv) {
  for (int i = 1; i < argc; ++i) {
    const std::string_view arg = argv[i];
    if (arg == "--help" || arg == "-h") {
      std::print("{}", usage);
      return 0;
    }
  }
  Options options;
  try {
    options = ParseOptions(argc, argv);
  } catch (const std::runtime_error &error) {
    std::println(stderr, "{}\n{}", error.what(), usage);
    return 1;
  }

  try {
    if (options.mode == "video") {
      return DownloadVideo(options);
    }
    const auto channel = ChannelUrl(options.author);
    if (options.mode == "author") {
      return ListAuthorVideos(options, channel);
    }
    return ListPlaylists(options, channel);
  } catch (const std::runtime_error &error) {
    std::println(stderr, "{}", error.what());
    return 1;
  }
}
