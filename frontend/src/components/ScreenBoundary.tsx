import {Component} from 'react';
import type {ErrorInfo,ReactNode} from 'react';
import {Link} from 'react-router-dom';
import {Card,EmptyState,SectionHeading} from './ui/card';
import {Button} from './ui/button';

type Props={children:ReactNode;resetKey:string;title:string};
type State={error:Error|null};

/**
 * A page-level render failure must never leave an empty workspace.
 * Navigation to another screen clears the failure; Retry keeps the user on
 * the same route for transient state problems.
 */
export class ScreenBoundary extends Component<Props,State>{
  state:State={error:null};
  static getDerivedStateFromError(error:Error):State{return {error};}
  componentDidCatch(error:Error,info:ErrorInfo){console.error('TokANSH screen render failed',error,info.componentStack);}
  componentDidUpdate(previous:Props){
    if(previous.resetKey!==this.props.resetKey&&this.state.error)this.setState({error:null});
  }
  render(){
    if(this.state.error)return <>
     <SectionHeading title={this.props.title} description="The workspace stopped this screen before it could display business data."/>
     <Card>
      <EmptyState title="This screen could not be displayed" description="No financial action was completed by this render failure. Retry the screen, or check System Status before continuing."/>
      <div className="mt-4 flex flex-wrap gap-2">
       <Button onClick={()=>this.setState({error:null})}>Retry screen</Button>
       <Button asChild variant="secondary"><Link to="/system">View System Status</Link></Button>
      </div>
     </Card>
    </>;
    return this.props.children;
  }
}
