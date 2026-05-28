TARGET = check_python
OBJS   = check_python.o

$(TARGET): $(OBJS)
	$(CC) $(LDFLAGS) -static  $(OBJS) -o $(TARGET)

%.o: %.c
	$(CC) $(CFLAGS) -c $< -o $@

clean:
	rm -f $(OBJS) $(TARGET)
