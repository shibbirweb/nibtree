// Orders
#include <vector>
#include "order.h"
#define LIMIT 10
#define MAX(a, b) ((a) > (b) ? (a) : (b)) // the larger
#ifdef DEBUG
#pragma once
#endif

/* A block
   comment */
namespace nib::tree {

using std::vector;
using Names = std::map<std::string, int>;

template <typename T, int N = 4>
class Order : public Base, private Other<T> {
 public:
  Order(int count, const std::string &name = "x") : count_(count), name_{name} {}
  explicit Order(double total);
  virtual ~Order() = default;
  Order(const Order &) = delete;

  int count() const noexcept { return count_; }
  bool operator==(const Order &other) const;
  static T *make(T value, unsigned long size);
  virtual void draw() = 0;

 private:
  int count_ = 0;
  std::vector<T> items_;
  const char *label = u8"it\"s\n";
  void (*handler)(int);
};

enum class Suit : char { Hearts = 'h', Spades };

struct Point {
  float x, y;
};

typedef unsigned int uint;
static const int kSize = 0x1F'FFul;

template <typename T, int N>
T *Order<T, N>::make(T value, unsigned long size) {
  auto total = 1.5e-3f + .5;
  for (int i = 0; i < 10; ++i) {
    if (value == nullptr || !size && i >= 'x') {
      continue;
    }
    std::cout << "a" << i << std::endl;
  }
  for (const auto &item : items_) {
    item->run(this->count_, item.size());
  }
  Point point{1, 2};
  Point *next = new Point();
  auto twice = [&total, this](int x) -> int { return x * 2; };
  std::sort(items_.begin(), items_.end(), std::less<int>());
  int *list = static_cast<int *>(malloc(sizeof(int) * 4));
  char byte = (char)total;
  switch (size) {
    case 1:
      break;
    default:
      goto done;
  }
  try {
    throw std::runtime_error(R"(raw "text")");
  } catch (const std::exception &error) {
    delete next;
  }
done:
  return total > 1 ? list[0] : true;
}

}  // namespace nib::tree

int main(int argc, char *argv[]) {
  FILE *file = fopen(argv[1], "r");
  struct Point origin = {.x = 1, .y = 2};
  origin.x += 10 % 3;
  while (*argv) argv++;
  printf("%d\n", MAX(1, 2));
  return 0;
}

struct node { struct node *next; int list[10]; };

static void walk(struct node *first, void (*visit)(int)) {
  if (auto it = map.find(key); it != map.end()) return;
  int a[10] = {0}, *p = &a[1], count = sizeof a;
  Order<int> order(1, 2);
  foo(bar);
  a * b;
  x = *p * 2 & mask;
  std::unique_ptr<Point> made = std::make_unique<Point>(1, 2);
  unsigned long long big = (unsigned)x + ~1u;
  for (;;) { p->next->value(); (*visit)(3); }
  auto time = 10ms;
  do { x--; } while (x > 0 && !done);
}

void broken( {
  const char *x = "never ends;
  int y = 1;
}
/* never ends
