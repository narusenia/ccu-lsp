// expect: count=4000
// expect: got 30
import std::io, std::thread, std::thread::channel;

Mutex g_lock;
int g_count;

fn int worker(void* arg)
{
	int times = *(int*)arg;
	for (int i = 0; i < times; i++)
	{
		g_lock.lock();
		defer g_lock.unlock();
		g_count++;
	}
	return 0;
}

fn int producer(void* arg)
{
	BufferedChannel{int}* ch = arg;
	for (int i = 1; i <= 3; i++) ch.push(i * 10)!!;
	ch.close();
	return 0;
}

fn void main()
{
	g_lock.init()!!;
	defer g_lock.destroy();
	int n = 1000;
	Thread[4] ts;
	foreach (&t : ts) t.create(&worker, &n)!!;
	foreach (t : ts) t.join()!!;
	io::printfn("count=%d", g_count);

	BufferedChannel{int}* ch = channel::create_buffered(mem, 4)!!;
	defer ch.destroy();
	Thread p;
	p.create(&producer, ch)!!;
	while (try v = ch.pop()) io::printfn("got %d", v);  // pop fails after close + drain
	p.join()!!;
}
