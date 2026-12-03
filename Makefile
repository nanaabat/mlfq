CC      = gcc
CFLAGS  = -Wall -Wextra -std=c11
TARGET  = multilevel

.PHONY: all clean test sample

all: $(TARGET)

$(TARGET): multilevel.c
	$(CC) $(CFLAGS) -o $(TARGET) multilevel.c

# Feed the checked-in workload and show the schedule.
sample: $(TARGET)
	@./$(TARGET) < sample_input.txt

# Rebuild with the warning flags above and compare stdout to a known run.
test: $(TARGET)
	./$(TARGET) < sample_input.txt > sample_run.out
	diff -u sample_output.txt sample_run.out
	rm -f sample_run.out
	if printf '0\n' | ./$(TARGET) >/dev/null 2>sample_run.err; then exit 1; fi
	grep -q "between 1 and 10" sample_run.err
	rm -f sample_run.err
	python3 -m py_compile send_job_data.py

clean:
	rm -f $(TARGET) sample_run.out sample_run.err
