module sample::shapes;

<*
 A circle around the origin.
*>
struct Circle
{
	double radius;
}

<*
 The area of the circle.

 @return "radius squared times pi"
*>
fn double Circle.area(&self)
{
	return self.radius * self.radius * 3.14159;
}
