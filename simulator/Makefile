SOURCE := ../components/arcade
CXXFLAGS ?= -O2 -Wall -Wextra
CFLAGS ?= -O2

simulator: simulator.cpp engine.o canvas.o lua.o
	$(CXX) -std=c++20 $(CXXFLAGS) -o $@ $^ -lm

%.o: $(SOURCE)/%.cpp $(wildcard $(SOURCE)/*.h)
	$(CXX) -std=c++20 $(CXXFLAGS) -c -o $@ $<

lua.o: $(SOURCE)/lua_core.c $(wildcard $(SOURCE)/lua_part*.c)
	$(CC) $(CFLAGS) -c -o $@ $<

test: simulator
	./simulator ../games

clean:
	rm -f simulator *.o

.PHONY: test clean
