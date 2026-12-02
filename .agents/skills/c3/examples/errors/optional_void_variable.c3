// Wrong habit: storing the result of a void? function. Use @catch(f()) to get a fault, or if (catch err = f()).
// error: The use of 'void?' as a variable type is not permitted
fn void? work() {}
fn void use() { void? r = work(); }
