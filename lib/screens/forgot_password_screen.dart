

import 'package:flutter/material.dart';
import 'package:plant_pal/screens/signin_screen.dart';

class ForgotPasswordScreen extends StatefulWidget{
  


  @override 
  _ForgotPasswordPageState createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordScreen>{
  final _usernameController = new TextEditingController();
  final _passwordController = new TextEditingController();

  @override
  void dispose(){
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context){
    return(
      Scaffold(
        appBar: AppBar(
                  title: Text('Forgot Password'),
                  leading: IconButton(
                    icon: Icon(Icons.arrow_back),
                    onPressed: () {
                      if (Navigator.of(context).canPop()) {
                        Navigator.of(context).pop();
                      } else {
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute(builder: (context) => SigninScreen()),
                        );
                      }
                    },
                  ),
                ),
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(30.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                
                Text('Reset Your Password'),
                SizedBox(height: 30.0),
                TextField(
                  controller: _usernameController,
                  decoration: InputDecoration(
                    labelText: 'email',
                    border: OutlineInputBorder(),
                  ),
                ),
                SizedBox(height: 20.0,),
                SizedBox(
                  height: 50.0,
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      final email = _usernameController.text.trim();
                      if (email.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Please enter your email address')),
                        );
                        return;
                      }
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Password reset is not available yet. Please contact support.')),
                      );
                    },
                    child: Text('Send Reset Link'),
                  ),
                ),
              ],
            ),
            ),
        ),
      )
    );
  }
}