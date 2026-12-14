// A small C++ module, enough of the language to colour.
#include <map>
#include <string>
#include <vector>

namespace words {

constexpr int kLimit = 3;

class Counter {
 public:
  void add(const std::string& word) { counts_[word] += 1; }
  std::size_t distinct() const { return counts_.size(); }

 private:
  std::map<std::string, int> counts_;
};

}  // namespace words

int main() {
  words::Counter counter;
  counter.add("fox");
  return static_cast<int>(counter.distinct());
}
